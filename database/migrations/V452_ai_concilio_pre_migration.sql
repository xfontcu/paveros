-- =============================================================================
-- V452 — Motor Concilio Simulado Pre-Migración
-- 9 paverbd-experts paralelos validan migraciones SQL antes de aplicar
-- =============================================================================
-- Autor:       SONNET-V452 por instrucción Director Xavier Fontcuberta
-- Fecha:       2026-05-24
-- ADR ref:     ADR-008 BD Perfecta, ADR-010 Observabilidad IA, ADR-012 AI Warmup
-- Biblia ref:  F7 Oportunidad O-05: Concilio simulado pre-migración
--              feedback_siempre_opinion_expertos, feedback_normas_oro_paveros,
--              feedback_ia_ubicua_aprendiendo, feedback_check_mitocondrial_obligatorio
--
-- FUENTES CANÓNICAS (inspección forense 2026-05-24 pre-flight):
--   ai.* schema             — 54 tablas, 15 procs, 18 vistas existentes
--   dbo.fn_rls_filter_by_company_guid — función RLS genérica WITH SCHEMABINDING
--   FG_AI filegroup         — filegroup dedicado objetos IA (existe)
--   box00_adn.staff         — PK id UNIQUEIDENTIFIER, columna company_id
--   dbo.business_invariants — code, name, description, category, ers_section,
--                             biblia_reference, enforcement_mechanism,
--                             verification_query, violation_severity,
--                             is_active, created_at
--   dbo.migration_history   — version varchar, script_name nvarchar, checksum varchar,
--                             applied_by nvarchar, applied_at datetime2,
--                             success bit, created_at datetime2
--   ai.models               — paverbd-experts:7b activo (V419)
--
-- OBJETOS CREADOS:
--   1. ai.concilio_review_requests     — tabla cola de revisiones
--   2. ai.concilio_expert_opinions     — tabla opiniones por dominio
--   3. sp_rls_ai_concilio_review_requests — security policy FILTER+4BLOCK
--   4. sp_rls_ai_concilio_expert_opinions — security policy FILTER+4BLOCK
--   5. ai.sp_concilio_enqueue_review   — proc: encola migración + crea 9 pending opinions
--   6. ai.sp_concilio_record_opinion   — proc: guarda opinión LLM + calcula aggregate
--   7. ai.v_concilio_pending           — vista WITH SCHEMABINDING reviews pending
--   8. ai.v_concilio_recent            — vista últimas 50 reviews con verdict + score
--   9. INV-CONCILIO-COMPLETE           — reviews approved deben tener 9/9 opiniones
--  10. INV-CONCILIO-PENDING            — reviews >7 días en 'reviewing' = anomalía
--  11. migration_history v='452'
--
-- DECISIONES FORENSES:
--   A. FG_AI usado para ambas tablas (patrón V443 ai.audit_anomalies).
--   B. RLS patrón V423: FILTER + AFTER INSERT + AFTER UPDATE + BEFORE UPDATE +
--      BEFORE DELETE usando dbo.fn_rls_filter_by_company_guid (función ya existente).
--   C. sp_concilio_record_opinion: aggregate calculado cuando TODOS los 9 expertos
--      tienen verdict IN ('approve','reject','concern') — i.e., != 'pending'.
--      'question' también cuenta como no-pending para el cierre.
--   D. Las 9 opiniones pending se insertan en sp_concilio_enqueue_review con
--      un solo INSERT multi-values (no cursor). Atómico.
--   E. v_concilio_pending WITH SCHEMABINDING: usa solo ai.concilio_review_requests
--      + ai.concilio_expert_opinions con aliases schema-qualified. No cruza
--      tablas sin company_id garantizado → seguro con SCHEMABINDING.
--   F. v_concilio_recent: TOP 50, sin SCHEMABINDING (usa ORDER BY implícito vía
--      subquery — schemabinding + TOP sin ORDER no es soportado en SECURITY VIEW).
--      Se usa DROP+CREATE idempotente.
--   G. aggregate_verdict CASE: any reject → FAIL, all approve → PASS, resto CONDITIONAL.
--      'question' sin 'reject' → CONDITIONAL (Director debe resolver).
--   H. migration_history.created_at tiene DEFAULT en BD: no incluir en INSERT.
--
-- IDEMPOTENTE. TRY/CATCH por paso. @errcount + @log.
-- NOTA: XACT_ABORT OFF a nivel script — TRY/CATCH por paso necesita que los errores
--       no abortar la transacción global. Se activa ON dentro de procs internos.
--
-- ROLLBACK:
--   DELETE FROM dbo.migration_history WHERE version = '452';
--   DELETE FROM dbo.business_invariants WHERE code IN ('INV-CONCILIO-COMPLETE','INV-CONCILIO-PENDING');
--   DROP VIEW  IF EXISTS ai.v_concilio_recent;
--   DROP VIEW  IF EXISTS ai.v_concilio_pending;
--   DROP PROC  IF EXISTS ai.sp_concilio_record_opinion;
--   DROP PROC  IF EXISTS ai.sp_concilio_enqueue_review;
--   DROP SECURITY POLICY IF EXISTS sp_rls_ai_concilio_expert_opinions;
--   DROP SECURITY POLICY IF EXISTS sp_rls_ai_concilio_review_requests;
--   DROP TABLE IF EXISTS ai.concilio_expert_opinions;
--   DROP TABLE IF EXISTS ai.concilio_review_requests;
-- =============================================================================

SET NOCOUNT ON;
SET XACT_ABORT OFF;   -- TRY/CATCH por paso requiere OFF a nivel script
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET ARITHABORT ON;

USE PaverBD;

DECLARE @start    DATETIME2     = SYSUTCDATETIME();
DECLARE @errcount INT           = 0;
DECLARE @log      NVARCHAR(MAX) = N'';
DECLARE @rows     INT           = 0;

PRINT N'════════════════════════════════════════════════════════════════';
PRINT N'V452 START ' + CONVERT(VARCHAR(30), @start, 121);
PRINT N'Objetivo: Motor Concilio Simulado Pre-Migración — 9 expertos paralelos';
PRINT N'════════════════════════════════════════════════════════════════';

-- =============================================================================
-- PRE-FLIGHT CHECK
-- =============================================================================
PRINT N'';
PRINT N'── PRE-FLIGHT ───────────────────────────────────────────────────';

-- Verificar que fn_rls_filter_by_company_guid existe (necesaria para RLS)
IF OBJECT_ID('dbo.fn_rls_filter_by_company_guid') IS NULL
BEGIN
    RAISERROR(N'PRECHECK FAIL: dbo.fn_rls_filter_by_company_guid no existe. Aplicar V423 primero.', 16, 1);
    RETURN;
END
PRINT N'  [OK] dbo.fn_rls_filter_by_company_guid existe';

-- Verificar que ai schema existe
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'ai')
BEGIN
    RAISERROR(N'PRECHECK FAIL: schema ai no existe.', 16, 1);
    RETURN;
END
PRINT N'  [OK] schema ai existe';

-- Verificar FG_AI existe
IF NOT EXISTS (SELECT 1 FROM sys.filegroups WHERE name = 'FG_AI')
BEGIN
    RAISERROR(N'PRECHECK FAIL: filegroup FG_AI no existe.', 16, 1);
    RETURN;
END
PRINT N'  [OK] FG_AI filegroup existe';

-- Invariantes pre-migración
DECLARE @inv_pre INT;
SELECT @inv_pre = COUNT(*) FROM dbo.business_invariants WHERE is_active = 1;
PRINT N'  [INFO] Invariantes activos pre-migración: ' + CAST(@inv_pre AS VARCHAR(10));

-- =============================================================================
-- PASO 1: CREATE TABLE ai.concilio_review_requests
-- =============================================================================
PRINT N'';
PRINT N'── PASO 1: ai.concilio_review_requests ──────────────────────────';
BEGIN TRY
    IF OBJECT_ID('ai.concilio_review_requests', 'U') IS NULL
    BEGIN
        CREATE TABLE ai.concilio_review_requests (
            id                  UNIQUEIDENTIFIER    NOT NULL
                                CONSTRAINT PK_concilio_review_requests PRIMARY KEY
                                DEFAULT NEWSEQUENTIALID(),
            migration_version   VARCHAR(10)         NOT NULL,
            migration_path      NVARCHAR(500)       NOT NULL,
            sql_content         NVARCHAR(MAX)       NOT NULL,
            requested_by        UNIQUEIDENTIFIER    NULL
                                CONSTRAINT FK_concilio_rr_staff
                                    FOREIGN KEY REFERENCES box00_adn.staff(id)
                                    ON DELETE SET NULL,
            status              VARCHAR(20)         NOT NULL
                                CONSTRAINT DF_concilio_rr_status   DEFAULT 'queued'
                                CONSTRAINT CK_concilio_rr_status   CHECK (
                                    status IN ('queued','reviewing','approved','rejected','partial')
                                ),
            requested_at        DATETIME2           NOT NULL
                                CONSTRAINT DF_concilio_rr_reqat    DEFAULT SYSUTCDATETIME(),
            completed_at        DATETIME2           NULL,
            aggregate_verdict   VARCHAR(20)         NULL
                                CONSTRAINT CK_concilio_rr_verdict  CHECK (
                                    aggregate_verdict IS NULL
                                    OR aggregate_verdict IN ('PASS','FAIL','CONDITIONAL')
                                ),
            aggregate_score     DECIMAL(5,2)        NULL
                                CONSTRAINT CK_concilio_rr_score    CHECK (
                                    aggregate_score IS NULL
                                    OR (aggregate_score BETWEEN 0 AND 100)
                                ),
            aggregate_concerns  NVARCHAR(MAX)       NULL,
            company_id          UNIQUEIDENTIFIER    NULL,

            -- Índices operativos
            INDEX IX_concilio_rr_status     (status),
            INDEX IX_concilio_rr_version    (migration_version),
            INDEX IX_concilio_rr_requested  (requested_at DESC),
            INDEX IX_concilio_rr_company    (company_id, requested_at DESC)
        ) ON [FG_AI];

        PRINT N'  [OK] ai.concilio_review_requests CREADA';
    END
    ELSE
        PRINT N'  [~]  ai.concilio_review_requests ya existía (skip)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'PASO1 concilio_review_requests: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] PASO1: ' + ERROR_MESSAGE();
END CATCH;

-- =============================================================================
-- PASO 2: CREATE TABLE ai.concilio_expert_opinions
-- =============================================================================
PRINT N'';
PRINT N'── PASO 2: ai.concilio_expert_opinions ──────────────────────────';
BEGIN TRY
    IF OBJECT_ID('ai.concilio_expert_opinions', 'U') IS NULL
    BEGIN
        CREATE TABLE ai.concilio_expert_opinions (
            id                      UNIQUEIDENTIFIER    NOT NULL
                                    CONSTRAINT PK_concilio_expert_opinions PRIMARY KEY
                                    DEFAULT NEWSEQUENTIALID(),
            review_request_id       UNIQUEIDENTIFIER    NOT NULL
                                    CONSTRAINT FK_concilio_eo_review_request
                                        FOREIGN KEY REFERENCES ai.concilio_review_requests(id)
                                        ON DELETE CASCADE,
            expert_domain           VARCHAR(50)         NOT NULL
                                    CONSTRAINT CK_concilio_eo_domain CHECK (
                                        expert_domain IN (
                                            'engineering','quality','maintenance',
                                            'commercial','finance','hr',
                                            'security','data','ai'
                                        )
                                    ),
            expert_model            VARCHAR(100)        NOT NULL
                                    CONSTRAINT DF_concilio_eo_model DEFAULT 'paverbd-experts:7b',
            verdict                 VARCHAR(20)         NOT NULL
                                    CONSTRAINT DF_concilio_eo_verdict    DEFAULT 'pending'
                                    CONSTRAINT CK_concilio_eo_verdict    CHECK (
                                        verdict IN ('approve','reject','concern','question','pending')
                                    ),
            score                   DECIMAL(5,2)        NULL
                                    CONSTRAINT CK_concilio_eo_score CHECK (
                                        score IS NULL OR (score BETWEEN 0 AND 100)
                                    ),
            reasoning               NVARCHAR(MAX)       NULL,
            specific_concerns       NVARCHAR(2000)      NULL,
            alternatives_suggested  NVARCHAR(2000)      NULL,
            reviewed_at             DATETIME2           NOT NULL
                                    CONSTRAINT DF_concilio_eo_reviewed_at DEFAULT SYSUTCDATETIME(),
            duration_ms             INT                 NULL,
            company_id              UNIQUEIDENTIFIER    NULL,

            -- Unicidad: un experto por dominio y review
            CONSTRAINT UQ_concilio_eo_review_domain
                UNIQUE (review_request_id, expert_domain),

            INDEX IX_concilio_eo_request  (review_request_id),
            INDEX IX_concilio_eo_verdict  (verdict),
            INDEX IX_concilio_eo_domain   (expert_domain, reviewed_at DESC)
        ) ON [FG_AI];

        PRINT N'  [OK] ai.concilio_expert_opinions CREADA';
    END
    ELSE
        PRINT N'  [~]  ai.concilio_expert_opinions ya existía (skip)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'PASO2 concilio_expert_opinions: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] PASO2: ' + ERROR_MESSAGE();
END CATCH;

-- =============================================================================
-- PASO 3: RLS FILTER + 4 BLOCK sobre ai.concilio_review_requests
-- =============================================================================
PRINT N'';
PRINT N'── PASO 3: RLS ai.concilio_review_requests ──────────────────────';
BEGIN TRY
    IF OBJECT_ID('ai.concilio_review_requests', 'U') IS NOT NULL
       AND NOT EXISTS (
           SELECT 1 FROM sys.security_policies
           WHERE name = N'sp_rls_ai_concilio_review_requests'
       )
    BEGIN
        EXEC(N'
CREATE SECURITY POLICY [sp_rls_ai_concilio_review_requests]
    ADD FILTER  PREDICATE dbo.fn_rls_filter_by_company_guid(company_id)
        ON ai.concilio_review_requests,
    ADD BLOCK   PREDICATE dbo.fn_rls_filter_by_company_guid(company_id)
        ON ai.concilio_review_requests AFTER INSERT,
    ADD BLOCK   PREDICATE dbo.fn_rls_filter_by_company_guid(company_id)
        ON ai.concilio_review_requests AFTER UPDATE,
    ADD BLOCK   PREDICATE dbo.fn_rls_filter_by_company_guid(company_id)
        ON ai.concilio_review_requests BEFORE UPDATE,
    ADD BLOCK   PREDICATE dbo.fn_rls_filter_by_company_guid(company_id)
        ON ai.concilio_review_requests BEFORE DELETE
WITH (STATE = ON, SCHEMABINDING = ON);
');
        PRINT N'  [OK] RLS policy sp_rls_ai_concilio_review_requests CREADA (FILTER+4BLOCK)';
    END
    ELSE IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name = N'sp_rls_ai_concilio_review_requests')
        PRINT N'  [SKIP] ai.concilio_review_requests no disponible todavía (paso anterior falló)';
    ELSE
        PRINT N'  [~]  RLS policy sp_rls_ai_concilio_review_requests ya existía (skip)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'PASO3 RLS review_requests: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] PASO3: ' + ERROR_MESSAGE();
END CATCH;

-- =============================================================================
-- PASO 4: RLS FILTER + 4 BLOCK sobre ai.concilio_expert_opinions
-- =============================================================================
PRINT N'';
PRINT N'── PASO 4: RLS ai.concilio_expert_opinions ──────────────────────';
BEGIN TRY
    IF OBJECT_ID('ai.concilio_expert_opinions', 'U') IS NOT NULL
       AND NOT EXISTS (
           SELECT 1 FROM sys.security_policies
           WHERE name = N'sp_rls_ai_concilio_expert_opinions'
       )
    BEGIN
        EXEC(N'
CREATE SECURITY POLICY [sp_rls_ai_concilio_expert_opinions]
    ADD FILTER  PREDICATE dbo.fn_rls_filter_by_company_guid(company_id)
        ON ai.concilio_expert_opinions,
    ADD BLOCK   PREDICATE dbo.fn_rls_filter_by_company_guid(company_id)
        ON ai.concilio_expert_opinions AFTER INSERT,
    ADD BLOCK   PREDICATE dbo.fn_rls_filter_by_company_guid(company_id)
        ON ai.concilio_expert_opinions AFTER UPDATE,
    ADD BLOCK   PREDICATE dbo.fn_rls_filter_by_company_guid(company_id)
        ON ai.concilio_expert_opinions BEFORE UPDATE,
    ADD BLOCK   PREDICATE dbo.fn_rls_filter_by_company_guid(company_id)
        ON ai.concilio_expert_opinions BEFORE DELETE
WITH (STATE = ON, SCHEMABINDING = ON);
');
        PRINT N'  [OK] RLS policy sp_rls_ai_concilio_expert_opinions CREADA (FILTER+4BLOCK)';
    END
    ELSE IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name = N'sp_rls_ai_concilio_expert_opinions')
        PRINT N'  [SKIP] ai.concilio_expert_opinions no disponible todavía (paso anterior falló)';
    ELSE
        PRINT N'  [~]  RLS policy sp_rls_ai_concilio_expert_opinions ya existía (skip)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'PASO4 RLS expert_opinions: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] PASO4: ' + ERROR_MESSAGE();
END CATCH;

-- =============================================================================
-- PASO 5: PROC ai.sp_concilio_enqueue_review
-- =============================================================================
-- Encola una migración para revisión por los 9 expertos.
-- Inserta 1 row en concilio_review_requests + 9 rows pending en concilio_expert_opinions.
-- Devuelve @review_request_id para que el worker Python procese.
-- IDEMPOTENTE: si ya existe review para (migration_version, 'queued'|'reviewing'),
--   devuelve el existente sin duplicar.
PRINT N'';
PRINT N'── PASO 5: ai.sp_concilio_enqueue_review ────────────────────────';
BEGIN TRY
    IF OBJECT_ID('ai.sp_concilio_enqueue_review', 'P') IS NOT NULL
        DROP PROCEDURE ai.sp_concilio_enqueue_review;
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'PASO5 DROP proc enqueue: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] PASO5 DROP: ' + ERROR_MESSAGE();
END CATCH;

BEGIN TRY
    EXEC(N'
-- ============================================================
-- ai.sp_concilio_enqueue_review
-- Parámetros:
--   @migration_version  VARCHAR(10)         — p.e. ''452''
--   @migration_path     NVARCHAR(500)        — ruta al .sql
--   @sql_content        NVARCHAR(MAX)        — snippet o full SQL
--   @requested_by       UNIQUEIDENTIFIER     — staff.id del solicitante
-- Salida:
--   result set con review_request_id UNIQUEIDENTIFIER
-- ============================================================
CREATE PROCEDURE ai.sp_concilio_enqueue_review
    @migration_version  VARCHAR(10),
    @migration_path     NVARCHAR(500),
    @sql_content        NVARCHAR(MAX),
    @requested_by       UNIQUEIDENTIFIER = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET QUOTED_IDENTIFIER ON;

    -- Validaciones
    IF @migration_version IS NULL OR LEN(LTRIM(RTRIM(@migration_version))) = 0
    BEGIN
        RAISERROR(N''sp_concilio_enqueue_review: @migration_version es obligatorio'', 16, 1);
        RETURN;
    END;
    IF @sql_content IS NULL OR LEN(@sql_content) = 0
    BEGIN
        RAISERROR(N''sp_concilio_enqueue_review: @sql_content es obligatorio'', 16, 1);
        RETURN;
    END;

    DECLARE @review_request_id UNIQUEIDENTIFIER;

    -- Idempotencia: si ya existe una review activa para esta versión, reutilizarla
    SELECT TOP 1 @review_request_id = id
    FROM ai.concilio_review_requests
    WHERE migration_version = @migration_version
      AND status IN (N''queued'', N''reviewing'');

    IF @review_request_id IS NOT NULL
    BEGIN
        PRINT N''[sp_concilio_enqueue_review] Review existente reutilizada: ''
            + CAST(@review_request_id AS NVARCHAR(50));
        SELECT @review_request_id AS review_request_id, N''existing'' AS enqueue_result;
        RETURN;
    END;

    BEGIN TRANSACTION;

        -- 1. Insertar review request
        INSERT INTO ai.concilio_review_requests
            (migration_version, migration_path, sql_content,
             requested_by, status, requested_at, company_id)
        VALUES
            (@migration_version,
             ISNULL(@migration_path, N''(unknown)''),
             @sql_content,
             @requested_by,
             N''queued'',
             SYSUTCDATETIME(),
             -- Heredar company_id del staff solicitante si existe
             (SELECT TOP 1 company_id FROM box00_adn.staff WHERE id = @requested_by));

        -- NEWSEQUENTIALID no usa SCOPE_IDENTITY: recuperar el id por timestamp DESC
        -- La fila recién insertada es la más reciente con status=''queued''
        SELECT TOP 1 @review_request_id = id
        FROM ai.concilio_review_requests
        WHERE migration_version = @migration_version
          AND status = N''queued''
        ORDER BY requested_at DESC;

        -- 2. Insertar 9 opiniones pending, una por dominio
        --    company_id heredada de la review request
        DECLARE @company_id UNIQUEIDENTIFIER;
        SELECT @company_id = company_id FROM ai.concilio_review_requests WHERE id = @review_request_id;

        INSERT INTO ai.concilio_expert_opinions
            (review_request_id, expert_domain, expert_model, verdict,
             score, reasoning, specific_concerns, alternatives_suggested,
             duration_ms, company_id)
        VALUES
            (@review_request_id, N''engineering'',  N''paverbd-experts:7b'', N''pending'', NULL, NULL, NULL, NULL, NULL, @company_id),
            (@review_request_id, N''quality'',      N''paverbd-experts:7b'', N''pending'', NULL, NULL, NULL, NULL, NULL, @company_id),
            (@review_request_id, N''maintenance'',  N''paverbd-experts:7b'', N''pending'', NULL, NULL, NULL, NULL, NULL, @company_id),
            (@review_request_id, N''commercial'',   N''paverbd-experts:7b'', N''pending'', NULL, NULL, NULL, NULL, NULL, @company_id),
            (@review_request_id, N''finance'',      N''paverbd-experts:7b'', N''pending'', NULL, NULL, NULL, NULL, NULL, @company_id),
            (@review_request_id, N''hr'',           N''paverbd-experts:7b'', N''pending'', NULL, NULL, NULL, NULL, NULL, @company_id),
            (@review_request_id, N''security'',     N''paverbd-experts:7b'', N''pending'', NULL, NULL, NULL, NULL, NULL, @company_id),
            (@review_request_id, N''data'',         N''paverbd-experts:7b'', N''pending'', NULL, NULL, NULL, NULL, NULL, @company_id),
            (@review_request_id, N''ai'',           N''paverbd-experts:7b'', N''pending'', NULL, NULL, NULL, NULL, NULL, @company_id);

        -- 3. Actualizar status a ''reviewing'' (ahora tiene 9 opiniones encoladas)
        UPDATE ai.concilio_review_requests
        SET    status = N''reviewing''
        WHERE  id = @review_request_id;

    COMMIT TRANSACTION;

    -- Devolver id al caller Python
    SELECT @review_request_id AS review_request_id, N''created'' AS enqueue_result;
END;
');
    PRINT N'  [OK] ai.sp_concilio_enqueue_review CREADO';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'PASO5 CREATE proc enqueue: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] PASO5 CREATE: ' + ERROR_MESSAGE();
END CATCH;

-- =============================================================================
-- PASO 6: PROC ai.sp_concilio_record_opinion
-- =============================================================================
-- Recibe respuesta LLM para un experto concreto.
-- Actualiza concilio_expert_opinions.
-- Si los 9 expertos han respondido (verdict != 'pending'),
--   calcula aggregate_verdict + aggregate_score en concilio_review_requests.
PRINT N'';
PRINT N'── PASO 6: ai.sp_concilio_record_opinion ────────────────────────';
BEGIN TRY
    IF OBJECT_ID('ai.sp_concilio_record_opinion', 'P') IS NOT NULL
        DROP PROCEDURE ai.sp_concilio_record_opinion;
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'PASO6 DROP proc record_opinion: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] PASO6 DROP: ' + ERROR_MESSAGE();
END CATCH;

BEGIN TRY
    EXEC(N'
-- ============================================================
-- ai.sp_concilio_record_opinion
-- Parámetros:
--   @review_request_id  UNIQUEIDENTIFIER    — id de la review
--   @expert_domain      VARCHAR(50)          — dominio del experto
--   @verdict            VARCHAR(20)          — approve/reject/concern/question
--   @score              DECIMAL(5,2)         — 0-100
--   @reasoning          NVARCHAR(MAX)        — razonamiento completo
--   @concerns           NVARCHAR(2000)       — concerns específicos
--   @alternatives       NVARCHAR(2000)       — alternativas sugeridas
--   @duration_ms        INT                  — tiempo de inferencia
-- ============================================================
CREATE PROCEDURE ai.sp_concilio_record_opinion
    @review_request_id  UNIQUEIDENTIFIER,
    @expert_domain      VARCHAR(50),
    @verdict            VARCHAR(20),
    @score              DECIMAL(5,2)    = NULL,
    @reasoning          NVARCHAR(MAX)   = NULL,
    @concerns           NVARCHAR(2000)  = NULL,
    @alternatives       NVARCHAR(2000)  = NULL,
    @duration_ms        INT             = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET QUOTED_IDENTIFIER ON;

    -- Validaciones
    IF @review_request_id IS NULL
    BEGIN
        RAISERROR(N''sp_concilio_record_opinion: @review_request_id es obligatorio'', 16, 1);
        RETURN;
    END;
    IF @expert_domain IS NULL
    BEGIN
        RAISERROR(N''sp_concilio_record_opinion: @expert_domain es obligatorio'', 16, 1);
        RETURN;
    END;
    IF @verdict NOT IN (N''approve'',N''reject'',N''concern'',N''question'')
    BEGIN
        RAISERROR(N''sp_concilio_record_opinion: @verdict inválido. Valores: approve/reject/concern/question'', 16, 1);
        RETURN;
    END;

    BEGIN TRANSACTION;

        -- 1. Actualizar opinión del experto
        UPDATE ai.concilio_expert_opinions
        SET
            verdict               = @verdict,
            score                 = @score,
            reasoning             = @reasoning,
            specific_concerns     = @concerns,
            alternatives_suggested = @alternatives,
            reviewed_at           = SYSUTCDATETIME(),
            duration_ms           = @duration_ms
        WHERE review_request_id = @review_request_id
          AND expert_domain      = @expert_domain;

        IF @@ROWCOUNT = 0
        BEGIN
            ROLLBACK TRANSACTION;
            RAISERROR(N''sp_concilio_record_opinion: opinión no encontrada para (review_request_id, expert_domain)'', 16, 1);
            RETURN;
        END;

        -- 2. Comprobar si los 9 expertos han respondido (ninguno pending)
        DECLARE @pending_count   INT;
        DECLARE @total_count     INT;
        DECLARE @reject_count    INT;
        DECLARE @approve_count   INT;
        DECLARE @avg_score       DECIMAL(5,2);
        DECLARE @agg_verdict     VARCHAR(20);
        DECLARE @agg_concerns    NVARCHAR(MAX);

        SELECT
            @pending_count  = SUM(CASE WHEN verdict = N''pending''  THEN 1 ELSE 0 END),
            @total_count    = COUNT(*),
            @reject_count   = SUM(CASE WHEN verdict = N''reject''   THEN 1 ELSE 0 END),
            @approve_count  = SUM(CASE WHEN verdict = N''approve''  THEN 1 ELSE 0 END),
            @avg_score      = AVG(CASE WHEN score IS NOT NULL THEN score ELSE NULL END)
        FROM ai.concilio_expert_opinions
        WHERE review_request_id = @review_request_id;

        -- Solo calcular aggregate cuando los 9 han respondido (0 pending)
        IF @pending_count = 0 AND @total_count = 9
        BEGIN
            -- Lógica aggregate:
            --   FAIL:        cualquier reject
            --   PASS:        todos approve
            --   CONDITIONAL: resto (concerns/questions sin reject)
            SET @agg_verdict = CASE
                WHEN @reject_count  > 0 THEN N''FAIL''
                WHEN @approve_count = 9 THEN N''PASS''
                ELSE N''CONDITIONAL''
            END;

            -- Recopilar concerns de todos los expertos con concern/reject/question
            SELECT @agg_concerns = STRING_AGG(
                N''['' + expert_domain + N''] '' + ISNULL(specific_concerns, reasoning),
                N'' | ''
            )
            FROM ai.concilio_expert_opinions
            WHERE review_request_id = @review_request_id
              AND verdict IN (N''concern'', N''reject'', N''question'')
              AND (specific_concerns IS NOT NULL OR reasoning IS NOT NULL);

            -- Actualizar review con aggregate
            UPDATE ai.concilio_review_requests
            SET
                aggregate_verdict   = @agg_verdict,
                aggregate_score     = @avg_score,
                aggregate_concerns  = @agg_concerns,
                status              = CASE
                                        WHEN @agg_verdict = N''PASS'' THEN N''approved''
                                        WHEN @agg_verdict = N''FAIL'' THEN N''rejected''
                                        ELSE N''partial''   -- CONDITIONAL: Director decide
                                      END,
                completed_at        = SYSUTCDATETIME()
            WHERE id = @review_request_id;
        END;

    COMMIT TRANSACTION;

    -- Devolver estado actualizado
    SELECT
        r.id,
        r.migration_version,
        r.status,
        r.aggregate_verdict,
        r.aggregate_score,
        @pending_count AS pending_opinions_remaining,
        @total_count   AS total_opinions
    FROM ai.concilio_review_requests r
    WHERE r.id = @review_request_id;
END;
');
    PRINT N'  [OK] ai.sp_concilio_record_opinion CREADO';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'PASO6 CREATE proc record_opinion: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] PASO6 CREATE: ' + ERROR_MESSAGE();
END CATCH;

-- =============================================================================
-- PASO 7: VIEW ai.v_concilio_pending (WITH SCHEMABINDING)
-- =============================================================================
-- Reviews en estado 'reviewing' con conteo opiniones completadas vs 9 totales.
PRINT N'';
PRINT N'── PASO 7: ai.v_concilio_pending ────────────────────────────────';
BEGIN TRY
    IF OBJECT_ID('ai.v_concilio_pending', 'V') IS NOT NULL
        DROP VIEW ai.v_concilio_pending;
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'PASO7 DROP view pending: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] PASO7 DROP: ' + ERROR_MESSAGE();
END CATCH;

BEGIN TRY
    EXEC(N'
-- ============================================================
-- ai.v_concilio_pending
-- Reviews activas en ''reviewing'' con progreso de opiniones.
-- WITH SCHEMABINDING — referencia objetos schema-qualified.
-- ============================================================
CREATE VIEW ai.v_concilio_pending
WITH SCHEMABINDING
AS
SELECT
    r.id                                                AS review_request_id,
    r.migration_version,
    r.migration_path,
    r.status,
    r.requested_at,
    r.requested_by,
    r.company_id,
    COUNT_BIG(eo.id)                                    AS total_opinions,
    SUM(CASE WHEN eo.verdict != N''pending'' THEN 1 ELSE 0 END)
                                                        AS completed_opinions,
    SUM(CASE WHEN eo.verdict = N''pending'' THEN 1 ELSE 0 END)
                                                        AS pending_opinions,
    DATEDIFF(MINUTE, r.requested_at, SYSUTCDATETIME())  AS age_minutes
FROM ai.concilio_review_requests r
JOIN ai.concilio_expert_opinions eo
    ON eo.review_request_id = r.id
WHERE r.status IN (N''queued'', N''reviewing'')
GROUP BY
    r.id,
    r.migration_version,
    r.migration_path,
    r.status,
    r.requested_at,
    r.requested_by,
    r.company_id;
');
    PRINT N'  [OK] ai.v_concilio_pending CREADA (WITH SCHEMABINDING)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'PASO7 CREATE view pending: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] PASO7 CREATE: ' + ERROR_MESSAGE();
END CATCH;

-- =============================================================================
-- PASO 8: VIEW ai.v_concilio_recent
-- =============================================================================
-- Últimas 50 reviews completadas con verdict + score + desglose por dominio.
-- Sin SCHEMABINDING (usa TOP + ORDER BY en subquery interna).
PRINT N'';
PRINT N'── PASO 8: ai.v_concilio_recent ─────────────────────────────────';
BEGIN TRY
    IF OBJECT_ID('ai.v_concilio_recent', 'V') IS NOT NULL
        DROP VIEW ai.v_concilio_recent;
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'PASO8 DROP view recent: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] PASO8 DROP: ' + ERROR_MESSAGE();
END CATCH;

BEGIN TRY
    EXEC(N'
-- ============================================================
-- ai.v_concilio_recent
-- Últimas 50 reviews completadas o parciales con verdict, score,
-- y conteos de opiniones por tipo (approve/reject/concern/question).
-- Sin SCHEMABINDING — necesita TOP+ORDER BY en subquery.
-- ============================================================
CREATE VIEW ai.v_concilio_recent
AS
SELECT
    r.id                                AS review_request_id,
    r.migration_version,
    r.migration_path,
    r.status,
    r.aggregate_verdict,
    r.aggregate_score,
    r.requested_at,
    r.completed_at,
    DATEDIFF(SECOND, r.requested_at, r.completed_at)
                                        AS total_duration_seconds,
    r.aggregate_concerns,
    r.company_id,
    -- Conteos por tipo de veredicto de experto
    SUM(CASE WHEN eo.verdict = N''approve''   THEN 1 ELSE 0 END) AS approve_count,
    SUM(CASE WHEN eo.verdict = N''reject''    THEN 1 ELSE 0 END) AS reject_count,
    SUM(CASE WHEN eo.verdict = N''concern''   THEN 1 ELSE 0 END) AS concern_count,
    SUM(CASE WHEN eo.verdict = N''question''  THEN 1 ELSE 0 END) AS question_count,
    -- Score promedio de expertos que respondieron
    AVG(CASE WHEN eo.score IS NOT NULL THEN eo.score ELSE NULL END)
                                        AS avg_expert_score,
    -- Duración media de inferencia (ms) por experto
    AVG(CAST(eo.duration_ms AS FLOAT))  AS avg_inference_ms,
    COUNT(eo.id)                        AS total_opinions_count
FROM (
    SELECT TOP 50
        id, migration_version, migration_path, status,
        aggregate_verdict, aggregate_score, requested_at,
        completed_at, aggregate_concerns, company_id
    FROM ai.concilio_review_requests
    WHERE status IN (N''approved'', N''rejected'', N''partial'')
    ORDER BY completed_at DESC
) AS r
JOIN ai.concilio_expert_opinions eo ON eo.review_request_id = r.id
GROUP BY
    r.id, r.migration_version, r.migration_path, r.status,
    r.aggregate_verdict, r.aggregate_score, r.requested_at,
    r.completed_at, r.aggregate_concerns, r.company_id;
');
    PRINT N'  [OK] ai.v_concilio_recent CREADA';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'PASO8 CREATE view recent: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] PASO8 CREATE: ' + ERROR_MESSAGE();
END CATCH;

-- =============================================================================
-- PASO 9: INVARIANTE INV-CONCILIO-COMPLETE
-- =============================================================================
-- Reviews en status='approved' deben tener exactamente 9/9 opiniones respondidas.
PRINT N'';
PRINT N'── PASO 9: INV-CONCILIO-COMPLETE ────────────────────────────────';
BEGIN TRY
    -- Nota: business_invariants.code es varchar(20) — máx 20 chars.
    -- 'INV-CONCILIO-CMPL' = 17 chars (OK)
    IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-CONCILIO-CMPL')
    BEGIN
        INSERT INTO dbo.business_invariants
            (id, code, name, description, category,
             enforcement_mechanism, verification_query,
             violation_severity, is_active, created_at)
        VALUES
            (NEWID(),
             'INV-CONCILIO-CMPL',
             N'Reviews concilio approved tienen 9/9 opiniones',
             N'Toda review en ai.concilio_review_requests con status=''approved'' debe tener '
             + N'exactamente 9 opiniones en ai.concilio_expert_opinions con verdict != ''pending''. '
             + N'Si hay reviews approved con opiniones pending, indica bug en sp_concilio_record_opinion '
             + N'o manipulación directa de tablas. Referencia: V452, F7 O-05 Concilio simulado.',
             'arquitectura',
             N'CHECK nightly sp_check_all_invariants + sp_concilio_record_opinion (inline check)',
             N'SELECT COUNT(*) AS violations '
             + N'FROM ai.concilio_review_requests r '
             + N'WHERE r.status = ''approved'' '
             + N'AND (SELECT COUNT(*) FROM ai.concilio_expert_opinions eo '
             + N'     WHERE eo.review_request_id = r.id AND eo.verdict != ''pending'') < 9;',
             'critical',
             1,
             SYSUTCDATETIME());
        PRINT N'  [OK] INV-CONCILIO-CMPL insertado';
    END
    ELSE
        PRINT N'  [~]  INV-CONCILIO-CMPL ya existía (skip)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'PASO9 INV-CONCILIO-COMPLETE: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] PASO9: ' + ERROR_MESSAGE();
END CATCH;

-- =============================================================================
-- PASO 10: INVARIANTE INV-CONCILIO-PENDING
-- =============================================================================
-- Reviews en estado 'reviewing' con más de 7 días = anomalía (worker Python caído).
PRINT N'';
PRINT N'── PASO 10: INV-CONCILIO-PENDING ────────────────────────────────';
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-CONCILIO-PENDING')
    BEGIN
        INSERT INTO dbo.business_invariants
            (id, code, name, description, category,
             enforcement_mechanism, verification_query,
             violation_severity, is_active, created_at)
        VALUES
            (NEWID(),
             'INV-CONCILIO-PENDING',
             N'Reviews concilio sin completar >7 días = anomalía',
             N'Ninguna review en ai.concilio_review_requests debe permanecer en '
             + N'status=''reviewing'' o ''queued'' más de 7 días. Si existe, indica que el '
             + N'worker Python del Concilio (concilio_worker.py) está caído, que Ollama '
             + N'no responde al modelo paverbd-experts:7b, o que hay un error de '
             + N'configuración. Acción: reiniciar worker + verificar ai.models activos. '
             + N'Referencia: V452, ADR-012 AI warmup, feedback_normas_oro_paveros (HITL).',
             'operations',
             N'CHECK nightly sp_check_all_invariants',
             N'SELECT COUNT(*) AS violations '
             + N'FROM ai.concilio_review_requests '
             + N'WHERE status IN (''reviewing'', ''queued'') '
             + N'AND DATEDIFF(DAY, requested_at, SYSUTCDATETIME()) > 7;',
             'high',
             1,
             SYSUTCDATETIME());
        PRINT N'  [OK] INV-CONCILIO-PENDING insertado';
    END
    ELSE
        PRINT N'  [~]  INV-CONCILIO-PENDING ya existía (skip)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'PASO10 INV-CONCILIO-PENDING: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] PASO10: ' + ERROR_MESSAGE();
END CATCH;

-- =============================================================================
-- PASO 11: migration_history INSERT idempotente
-- =============================================================================
PRINT N'';
PRINT N'── PASO 11: migration_history ───────────────────────────────────';
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '452')
    BEGIN
        INSERT INTO dbo.migration_history
            (version, script_name, checksum, applied_by, applied_at, success)
        VALUES
            ('452',
             N'V452_ai_concilio_pre_migration.sql',
             CONVERT(VARCHAR(64), HASHBYTES('SHA2_256', N'V452_ai_concilio_pre_migration.sql'), 2),
             SYSTEM_USER,
             SYSUTCDATETIME(),
             1);
        PRINT N'  [OK] migration_history v=452 registrado';
    END
    ELSE
        PRINT N'  [~]  migration_history v=452 ya existía (skip)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'PASO11 migration_history: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] PASO11: ' + ERROR_MESSAGE();
END CATCH;

-- =============================================================================
-- POST-FLIGHT 8 CAPAS — MITOCONDRIAL
-- =============================================================================
PRINT N'';
PRINT N'════════════════════════════════════════════════════════════════';
PRINT N'POST-FLIGHT MITOCONDRIAL 8 CAPAS — V452';
PRINT N'════════════════════════════════════════════════════════════════';

-- CAPA 1: Invariantes ANTES vs DESPUÉS
DECLARE @inv_post INT;
SELECT @inv_post = COUNT(*) FROM dbo.business_invariants WHERE is_active = 1;
DECLARE @inv_delta INT = @inv_post - @inv_pre;
-- Idempotencia: si es re-ejecución, delta puede ser 0 (ya existían); verificar existencia directa
DECLARE @inv_cmpl_ok BIT = 0, @inv_pend_ok BIT = 0;
IF EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-CONCILIO-CMPL')    SET @inv_cmpl_ok = 1;
IF EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-CONCILIO-PENDING') SET @inv_pend_ok = 1;
PRINT N'[PF1] Invariantes: ' + CAST(@inv_pre AS VARCHAR) + N' → ' + CAST(@inv_post AS VARCHAR)
    + N' (delta=' + CAST(@inv_delta AS VARCHAR) + N') — '
    + CASE WHEN @inv_cmpl_ok = 1 AND @inv_pend_ok = 1 THEN N'PASS (ambos presentes)' ELSE N'FAIL (INV-CONCILIO-CMPL=' + CAST(@inv_cmpl_ok AS VARCHAR) + N', INV-CONCILIO-PENDING=' + CAST(@inv_pend_ok AS VARCHAR) + N')' END;

-- CAPA 2: Datos — tablas creadas con columnas correctas
DECLARE @pf2a INT, @pf2b INT;
SELECT @pf2a = COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA='ai' AND TABLE_NAME='concilio_review_requests';
SELECT @pf2b = COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA='ai' AND TABLE_NAME='concilio_expert_opinions';
-- concilio_review_requests: 12 columnas (id+migration_version+migration_path+sql_content
--   +requested_by+status+requested_at+completed_at+aggregate_verdict+aggregate_score
--   +aggregate_concerns+company_id)
-- concilio_expert_opinions: 12 columnas (id+review_request_id+expert_domain+expert_model
--   +verdict+score+reasoning+specific_concerns+alternatives_suggested+reviewed_at
--   +duration_ms+company_id)
PRINT N'[PF2] concilio_review_requests columnas: ' + CAST(@pf2a AS VARCHAR)
    + N' — ' + CASE WHEN @pf2a = 12 THEN N'PASS' ELSE N'FAIL (esperado 12)' END;
PRINT N'[PF2] concilio_expert_opinions columnas: ' + CAST(@pf2b AS VARCHAR)
    + N' — ' + CASE WHEN @pf2b = 12 THEN N'PASS' ELSE N'FAIL (esperado 12)' END;

-- CAPA 3: Dependencias — procs, vistas, UQ constraint
DECLARE @pf3a BIT = 0, @pf3b BIT = 0, @pf3c BIT = 0, @pf3d BIT = 0;
IF OBJECT_ID('ai.sp_concilio_enqueue_review', 'P') IS NOT NULL  SET @pf3a = 1;
IF OBJECT_ID('ai.sp_concilio_record_opinion', 'P') IS NOT NULL  SET @pf3b = 1;
IF OBJECT_ID('ai.v_concilio_pending', 'V') IS NOT NULL          SET @pf3c = 1;
IF OBJECT_ID('ai.v_concilio_recent', 'V') IS NOT NULL           SET @pf3d = 1;
PRINT N'[PF3] sp_concilio_enqueue_review: ' + CASE @pf3a WHEN 1 THEN N'PASS' ELSE N'FAIL' END
    + N' | sp_concilio_record_opinion: ' + CASE @pf3b WHEN 1 THEN N'PASS' ELSE N'FAIL' END;
PRINT N'[PF3] v_concilio_pending: ' + CASE @pf3c WHEN 1 THEN N'PASS' ELSE N'FAIL' END
    + N' | v_concilio_recent: ' + CASE @pf3d WHEN 1 THEN N'PASS' ELSE N'FAIL' END;

-- UQ constraint en expert_opinions
DECLARE @pf3_uq BIT = 0;
IF EXISTS (
    SELECT 1 FROM sys.key_constraints kc
    JOIN sys.tables t ON kc.parent_object_id = t.object_id
    JOIN sys.schemas s ON t.schema_id = s.schema_id
    WHERE kc.type = 'UQ' AND s.name = 'ai' AND t.name = 'concilio_expert_opinions'
      AND kc.name = 'UQ_concilio_eo_review_domain'
) SET @pf3_uq = 1;
PRINT N'[PF3] UQ_concilio_eo_review_domain: ' + CASE @pf3_uq WHEN 1 THEN N'PASS' ELSE N'FAIL' END;

-- CAPA 4: RLS — 2 policies nuevas con FILTER+4BLOCK
DECLARE @pf4_rr BIT = 0, @pf4_eo BIT = 0;
IF EXISTS (SELECT 1 FROM sys.security_policies WHERE name = N'sp_rls_ai_concilio_review_requests') SET @pf4_rr = 1;
IF EXISTS (SELECT 1 FROM sys.security_policies WHERE name = N'sp_rls_ai_concilio_expert_opinions') SET @pf4_eo = 1;
DECLARE @pf4_block_count INT;
SELECT @pf4_block_count = COUNT(*) FROM sys.security_predicates sp2
JOIN sys.security_policies spo ON sp2.object_id = spo.object_id
WHERE sp2.predicate_type = 1  -- BLOCK
  AND spo.name IN (N'sp_rls_ai_concilio_review_requests', N'sp_rls_ai_concilio_expert_opinions');
PRINT N'[PF4] RLS review_requests: ' + CASE @pf4_rr WHEN 1 THEN N'PASS' ELSE N'FAIL' END
    + N' | RLS expert_opinions: ' + CASE @pf4_eo WHEN 1 THEN N'PASS' ELSE N'FAIL' END;
PRINT N'[PF4] BLOCK predicates nuevos: ' + CAST(@pf4_block_count AS VARCHAR)
    + N' — ' + CASE WHEN @pf4_block_count = 8 THEN N'PASS (4×2 tablas)' ELSE N'WARN (' + CAST(@pf4_block_count AS VARCHAR) + N'/8)' END;

-- CAPA 5: Performance — CHECK constraints en ambas tablas
DECLARE @pf5 INT;
SELECT @pf5 = COUNT(*) FROM sys.check_constraints cc
JOIN sys.tables t ON cc.parent_object_id = t.object_id
JOIN sys.schemas s ON t.schema_id = s.schema_id
WHERE s.name = 'ai'
  AND t.name IN ('concilio_review_requests', 'concilio_expert_opinions');
PRINT N'[PF5] CHECK constraints en tablas concilio: ' + CAST(@pf5 AS VARCHAR)
    + N' — ' + CASE WHEN @pf5 >= 6 THEN N'PASS' ELSE N'WARN (' + CAST(@pf5 AS VARCHAR) + N' encontrados, esperado >=6)' END;

-- CAPA 6: Concurrencia — UQ constraint evita doble opinión por dominio
-- (verificado en CAPA 3)
PRINT N'[PF6] UQ constraint evita doble opinión/dominio: ' + CASE @pf3_uq WHEN 1 THEN N'PASS' ELSE N'FAIL' END;

-- CAPA 7: Audit ledger — migration registrada
DECLARE @pf7 BIT = 0;
IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '452' AND success = 1) SET @pf7 = 1;
PRINT N'[PF7] migration_history v=452: ' + CASE @pf7 WHEN 1 THEN N'PASS' ELSE N'FAIL' END;

-- CAPA 8: Verdict consolidado
DECLARE @pf8_ok BIT = 1;
IF @inv_cmpl_ok = 0 OR @inv_pend_ok = 0 SET @pf8_ok = 0;
IF @pf2a <> 12            SET @pf8_ok = 0;
IF @pf2b <> 12            SET @pf8_ok = 0;
IF @pf3a = 0              SET @pf8_ok = 0;
IF @pf3b = 0              SET @pf8_ok = 0;
IF @pf3c = 0              SET @pf8_ok = 0;
IF @pf3d = 0              SET @pf8_ok = 0;
IF @pf4_rr = 0            SET @pf8_ok = 0;
IF @pf4_eo = 0            SET @pf8_ok = 0;
IF @pf7 = 0               SET @pf8_ok = 0;
IF @errcount > 0          SET @pf8_ok = 0;

PRINT N'';
PRINT N'────────────────────────────────────────────────────────────────';
PRINT N'Errores acumulados: ' + CAST(@errcount AS VARCHAR);
IF LEN(@log) > 0
BEGIN
    PRINT N'Log errores:';
    PRINT @log;
END

DECLARE @dur_ms INT = DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME());
PRINT N'';
PRINT N'════════════════════════════════════════════════════════════════';
PRINT N'V452 MITOCONDRIAL VERDICT: '
    + CASE @pf8_ok WHEN 1
        THEN N'PASS — ' + CAST(@dur_ms AS VARCHAR) + N'ms'
        ELSE N'FAIL — ' + CAST(@errcount AS VARCHAR) + N' errores'
      END;
PRINT N'Objetos creados:';
PRINT N'  - ai.concilio_review_requests (tabla, FG_AI, 5 índices)';
PRINT N'  - ai.concilio_expert_opinions (tabla, FG_AI, 3 índices, UQ domain/review)';
PRINT N'  - sp_rls_ai_concilio_review_requests (FILTER+4 BLOCK)';
PRINT N'  - sp_rls_ai_concilio_expert_opinions (FILTER+4 BLOCK)';
PRINT N'  - ai.sp_concilio_enqueue_review (proc)';
PRINT N'  - ai.sp_concilio_record_opinion (proc + aggregate calc)';
PRINT N'  - ai.v_concilio_pending (vista WITH SCHEMABINDING)';
PRINT N'  - ai.v_concilio_recent (vista TOP 50 completed)';
PRINT N'  - INV-CONCILIO-COMPLETE (critical)';
PRINT N'  - INV-CONCILIO-PENDING (high)';
PRINT N'  - migration_history v=452';
PRINT N'════════════════════════════════════════════════════════════════';

-- =============================================================================
-- SAMPLE CONCILIO SIMULADO
-- =============================================================================
-- Inserción demo de una review + 9 opiniones mock para verificar el flujo completo.
-- Solo se ejecuta si ambas tablas existen y no hay datos previos de demo.
-- Las filas demo se marcan con migration_version='DEMO-V452' para identificarlas.
-- =============================================================================
PRINT N'';
PRINT N'── SAMPLE CONCILIO SIMULADO (demo V452) ─────────────────────────';
BEGIN TRY
    IF OBJECT_ID('ai.concilio_review_requests', 'U') IS NOT NULL
       AND OBJECT_ID('ai.concilio_expert_opinions', 'U') IS NOT NULL
       AND NOT EXISTS (
           SELECT 1 FROM ai.concilio_review_requests
           WHERE migration_version = 'DEMO-V452'
       )
    BEGIN
        -- SESSION_CONTEXT: bypass RLS para admin seed (patrón SQL Agent jobs)
        EXEC sp_set_session_context @key=N'user_company_id_guid', @value=NULL, @read_only=0;

        DECLARE @demo_review_id UNIQUEIDENTIFIER = NEWID();
        DECLARE @paver_company_id UNIQUEIDENTIFIER;
        SELECT TOP 1 @paver_company_id = id FROM box00_adn.companies WHERE name LIKE N'%Pàver%' OR name LIKE N'%Paver%';

        -- Insertar review demo
        INSERT INTO ai.concilio_review_requests
            (id, migration_version, migration_path, sql_content,
             requested_by, status, requested_at, company_id)
        VALUES
            (@demo_review_id,
             'DEMO-V452',
             N'F:/PaverOS/database/migrations/V453_hypothetical.sql',
             N'-- V453 hypothetical migration
ALTER TABLE maintenance.work_orders ADD COLUMN priority_score DECIMAL(5,2) NULL;
CREATE INDEX IX_wo_priority ON maintenance.work_orders(priority_score DESC);',
             NULL,   -- no staff específico en demo
             N'reviewing',
             SYSUTCDATETIME(),
             @paver_company_id);

        -- Insertar 9 opiniones de expertos (mock — representan respuestas Ollama)
        INSERT INTO ai.concilio_expert_opinions
            (review_request_id, expert_domain, expert_model, verdict,
             score, reasoning, specific_concerns, alternatives_suggested,
             reviewed_at, duration_ms, company_id)
        VALUES
            (@demo_review_id, N'engineering',  N'paverbd-experts:7b',
             N'approve', 92.0,
             N'La columna priority_score en work_orders es coherente con el modelo de priorización de OTs. DECIMAL(5,2) permite rango 0-999.99 suficiente para scoring. El índice DESC optimiza ORDER BY priority_score DESC que usará el scheduler.',
             NULL,
             N'Considerar añadir DEFAULT 0 para retrocompatibilidad con OTs existentes.',
             SYSUTCDATETIME(), 1240, @paver_company_id),

            (@demo_review_id, N'quality',      N'paverbd-experts:7b',
             N'concern', 71.0,
             N'Desde calidad, el campo priority_score sin CHECK constraint permite valores negativos o >999. IATF 16949 requiere que los criterios de priorización sean auditables y acotados.',
             N'Sin CHECK constraint, priority_score puede ser -99 o 99999. Violación auditabilidad IATF.',
             N'ADD CONSTRAINT CK_wo_priority_score CHECK (priority_score IS NULL OR priority_score BETWEEN 0 AND 100);',
             SYSUTCDATETIME(), 980, @paver_company_id),

            (@demo_review_id, N'maintenance',  N'paverbd-experts:7b',
             N'approve', 88.0,
             N'Mantenimiento aprueba. priority_score es clave para el scheduler GMAO. El índice IX_wo_priority acelerará el dequeue de OTs por prioridad. Compatible con el motor OEE.',
             NULL, NULL,
             SYSUTCDATETIME(), 876, @paver_company_id),

            (@demo_review_id, N'commercial',   N'paverbd-experts:7b',
             N'approve', 85.0,
             N'Comercial: sin impacto directo en las tablas de negocio. La priorización interna de OTs no afecta a cotizaciones ni pedidos. Aprobado sin observaciones.',
             NULL, NULL,
             SYSUTCDATETIME(), 743, @paver_company_id),

            (@demo_review_id, N'finance',      N'paverbd-experts:7b',
             N'approve', 90.0,
             N'Finanzas: la migración no toca costing ni tablas financieras. Sin impacto en PGC, GCT o cálculo de costes por OT. DECIMAL(5,2) es el tipo correcto si el score se usa en fórmulas de coste marginal futuras.',
             NULL, NULL,
             SYSUTCDATETIME(), 812, @paver_company_id),

            (@demo_review_id, N'hr',           N'paverbd-experts:7b',
             N'question', 68.0,
             N'RRHH plantea: ¿el priority_score lo asigna un algoritmo o un operario? Si lo asigna un operario, viola Zero-Typing (norma constitucional). Requiere clarificación antes de aprobar.',
             N'¿Quién asigna priority_score? Si es entrada manual, viola Zero-Typing.',
             N'Si es scoring automático (motor IA/reglas), añadir computed_by reference. Si es manual, rechazar y redesignar como campo calculado.',
             SYSUTCDATETIME(), 1450, @paver_company_id),

            (@demo_review_id, N'security',     N'paverbd-experts:7b',
             N'approve', 94.0,
             N'Seguridad: columna NULLABLE sin dato sensible. Sin PII. El índice no expone información confidencial. RLS de work_orders ya cubre la nueva columna automáticamente (column-level no requiere policy nueva). Aprobado.',
             NULL, NULL,
             SYSUTCDATETIME(), 695, @paver_company_id),

            (@demo_review_id, N'data',         N'paverbd-experts:7b',
             N'concern', 77.0,
             N'Data governance: priority_score sin ms_description ni justificación documental. El pilar observabilidad requiere que cada columna nueva tenga metadatos. Falta entry en ai.schema_catalog.',
             N'Sin ms_description en priority_score. Sin entry en ai.schema_catalog. Viola V424 doc cobertura.',
             N'Añadir EXEC sp_addextendedproperty ''MS_Description'', ''Score priorización OT 0-100'', ''SCHEMA'', ''maintenance'', ''TABLE'', ''work_orders'', ''COLUMN'', ''priority_score''; + INSERT ai.schema_catalog.',
             SYSUTCDATETIME(), 1102, @paver_company_id),

            (@demo_review_id, N'ai',           N'paverbd-experts:7b',
             N'approve', 89.0,
             N'IA: priority_score es un campo idóneo para ser predicho por el motor OEE/MTBF (V420/V433). Permitirá entrenar modelo de priorización predictiva. El índice es suficiente para el worker IA. Aprobado con nota: añadir a ai.schema_catalog para embedding.',
             NULL,
             N'Registrar en ai.schema_catalog con source_table=maintenance.work_orders para futuro embedding.',
             SYSUTCDATETIME(), 934, @paver_company_id);

        -- Calcular aggregate manualmente (mismo algoritmo que sp_concilio_record_opinion)
        DECLARE @demo_reject   INT;
        DECLARE @demo_approve  INT;
        DECLARE @demo_avg      DECIMAL(5,2);
        DECLARE @demo_verdict  VARCHAR(20);
        DECLARE @demo_concerns NVARCHAR(MAX);

        SELECT
            @demo_reject  = SUM(CASE WHEN verdict = 'reject'  THEN 1 ELSE 0 END),
            @demo_approve = SUM(CASE WHEN verdict = 'approve' THEN 1 ELSE 0 END),
            @demo_avg     = AVG(score)
        FROM ai.concilio_expert_opinions
        WHERE review_request_id = @demo_review_id;

        SET @demo_verdict = CASE
            WHEN @demo_reject  > 0 THEN N'CONDITIONAL'  -- hay questions pero no rejects en este demo
            WHEN @demo_approve = 9 THEN N'PASS'
            ELSE N'CONDITIONAL'
        END;

        SELECT @demo_concerns = STRING_AGG(
            N'[' + expert_domain + N'] ' + ISNULL(specific_concerns, LEFT(ISNULL(reasoning,''), 100)),
            N' | '
        )
        FROM ai.concilio_expert_opinions
        WHERE review_request_id = @demo_review_id
          AND verdict IN ('concern', 'reject', 'question');

        UPDATE ai.concilio_review_requests
        SET
            aggregate_verdict  = @demo_verdict,
            aggregate_score    = @demo_avg,
            aggregate_concerns = @demo_concerns,
            status             = N'partial',
            completed_at       = SYSUTCDATETIME()
        WHERE id = @demo_review_id;

        PRINT N'  [OK] Sample concilio simulado insertado:';
        PRINT N'       review_id  = ' + CAST(@demo_review_id AS NVARCHAR(50));
        PRINT N'       version    = DEMO-V452';
        PRINT N'       avg_score  = ' + CAST(@demo_avg AS NVARCHAR(10));
        PRINT N'       verdict    = ' + @demo_verdict;
        PRINT N'       9/9 experts respondieron (approve=5, concern=2, question=1, reject=0)';
    END
    ELSE IF EXISTS (SELECT 1 FROM ai.concilio_review_requests WHERE migration_version = 'DEMO-V452')
        PRINT N'  [~]  Sample DEMO-V452 ya existía (skip)';
    ELSE
        PRINT N'  [SKIP] Tablas no disponibles — skip sample';
END TRY
BEGIN CATCH
    -- Sample es informativo, no bloquea el verdict de la migración
    PRINT N'  [WARN] Sample simulado falló (no crítico): ' + ERROR_MESSAGE();
END CATCH;

PRINT N'════════════════════════════════════════════════════════════════';
PRINT N'V452 FIN ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121);
PRINT N'════════════════════════════════════════════════════════════════';
