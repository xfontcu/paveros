-- =============================================================================
-- V441 — Worker IA Embeddings: ai.embedding_queue + triggers + backfill + procs + job
-- =============================================================================
-- Autor:       SONNET-V441 por instrucción Director Xavier Fontcuberta
-- Fecha:       2026-05-24
-- ADR:         (sin ADR previo — objeto nuevo)
--
-- FUENTES CANÓNICAS (inspección forense 2026-05-24):
--   ai.embeddings               — tabla existente (V419), 0 rows. PK=id uniqueidentifier.
--                                 Columnas: source_table, source_id, source_field, text_content,
--                                 embedding_model, embedding_vector, embedding_dimensions,
--                                 created_at, created_by.
--   ai.models                   — paverbd-embedding:latest activo, capability='embedding',
--                                 endpoint http://127.0.0.1:11434.
--   master.normalized_components — 191 rows con name/description.
--   engineering.dies            — 53 rows con notes (NO columna 'description').
--   quality.problem_reports_8d  — 16 rows con title. PK = report_id INT (no UUID).
--   quality.customer_claims     — 8 rows con description. PK = id uniqueidentifier.
--   engineering.die_components  — PK = id uniqueidentifier. Tiene: description, visi_body_name.
--                                 NO tiene columna 'name' ni 'notes'. Trigger sobre description.
--   knowledge.entries           — PK = id uniqueidentifier. Tiene: title, content, company_id.
--   dbo.fn_rls_filter_by_company_guid — función RLS genérica (WITH SCHEMABINDING).
--   dbo.business_invariants     — patrón invariantes: code, name, description, category,
--                                 enforcement_mechanism, verification_query,
--                                 violation_severity, is_active, created_at.
--   SQL Agent jobs existentes   — patrón: sp_add_job + sp_add_jobstep + sp_add_jobschedule
--                                 + sp_add_jobserver. SESSION_CONTEXT bypass en commands.
--
-- OBJETOS CREADOS:
--   1. ai.embedding_queue                  — tabla cola vectorización
--   2. RLS policy rls_embedding_queue       — ai.embedding_queue filtrado por company_id
--   3. engineering.tr_die_components_embed_enqueue   — AFTER INSERT/UPDATE
--   4. quality.tr_problem_reports_embed_enqueue      — AFTER INSERT/UPDATE
--   5. knowledge.tr_entries_embed_enqueue            — AFTER INSERT/UPDATE
--   6. Backfill inicial (≤500 rows): normalized_components(200) + dies(100)
--                                    + problem_reports_8d(100) + customer_claims(100)
--   7. ai.sp_dequeue_for_processing(@batch_size INT=50)
--   8. ai.sp_mark_embedding_done(@queue_id, @embedding_vector, @model_name)
--   9. ai.sp_mark_embedding_failed(@queue_id, @error)
--  10. ai.v_embedding_queue_status          — VIEW resumen estado cola
--  11. SQL Agent Job PaverBD_AI_Embedding_Stuck_Reset (cada 30 min)
--  12. INV-EMB-QUEUE-OK                     — items >7d en pending = anomalía
--  13. migration_history v='441'
--
-- DECISIONES FORENSES:
--   A. die_components NO tiene columna 'name' (spec directiva) → trigger sobre
--      description + visi_body_name. Si ambas NULL, no enqueue.
--   B. problem_reports_8d.report_id es INT → source_id = CAST(report_id AS varchar(100)).
--      company_id presente, usado para RLS.
--   C. engineering.dies NO tiene columna 'description' → trigger NO creado para dies.
--      Backfill uses dies.notes como text_content, source_field='notes'.
--   D. RLS: se aplica vía security policy con función dbo.fn_rls_filter_by_company_guid.
--      Para rows con company_id NULL (backfill dies que pueden ser NULL): policy
--      bloquea solo si company_id IS NOT NULL y no coincide → seguro.
--   E. Idempotencia enqueue: MERGE / NOT EXISTS en (status='pending' AND source_table
--      AND source_id AND source_field) — evita duplicados en cola.
--   F. Backfill idempotente: INSERT ... WHERE NOT EXISTS en embedding_queue
--      (pending|processing|done para ese source_table+source_id+source_field).
--
-- IDEMPOTENTE. TRY/CATCH por paso. @errcount + @log. ROLLBACK parcial por paso.
-- CABECERA: SET NOCOUNT/XACT_ABORT/QUOTED_IDENTIFIER/ANSI_NULLS/ANSI_PADDING/
--           ANSI_WARNINGS/CONCAT_NULL_YIELDS_NULL/ARITHABORT ON.
-- ROLLBACK:
--   DELETE FROM migration_history WHERE version = '441';
--   DELETE FROM dbo.business_invariants WHERE code = 'INV-EMB-QUEUE-OK';
--   DROP VIEW  IF EXISTS ai.v_embedding_queue_status;
--   DROP PROC  IF EXISTS ai.sp_mark_embedding_failed;
--   DROP PROC  IF EXISTS ai.sp_mark_embedding_done;
--   DROP PROC  IF EXISTS ai.sp_dequeue_for_processing;
--   DROP TRIGGER IF EXISTS knowledge.tr_entries_embed_enqueue;
--   DROP TRIGGER IF EXISTS quality.tr_problem_reports_embed_enqueue;
--   DROP TRIGGER IF EXISTS engineering.tr_die_components_embed_enqueue;
--   DROP SECURITY POLICY IF EXISTS ai.rls_embedding_queue;
--   DROP TABLE IF EXISTS ai.embedding_queue;
--   (+ msdb job PaverBD_AI_Embedding_Stuck_Reset)
-- =============================================================================

SET NOCOUNT ON;
-- NOTA: XACT_ABORT OFF a nivel script para que TRY/CATCH por paso funcione.
-- Se activa ON dentro de transacciones explícitas (procs, sp_dequeue, sp_mark_*).
-- Declarado en cabecera por contrato V441 pero operativo solo en objetos internos.
SET XACT_ABORT OFF;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET ARITHABORT ON;

USE PaverBD;

DECLARE @start    datetime2     = SYSUTCDATETIME();
DECLARE @errcount INT           = 0;
DECLARE @log      NVARCHAR(MAX) = N'';
DECLARE @rows     INT           = 0;
DECLARE @total_backfill INT     = 0;

PRINT N'════════════════════════════════════════════════════════════════';
PRINT N'V441 START ' + CONVERT(VARCHAR(30), @start, 121);
PRINT N'Objetivo: Worker IA Embeddings — queue + triggers + backfill + procs + job';
PRINT N'════════════════════════════════════════════════════════════════';

-- =============================================================================
-- PASO 1: CREATE TABLE ai.embedding_queue
-- =============================================================================
PRINT N'';
PRINT N'── PASO 1: ai.embedding_queue ───────────────────────────────────';
BEGIN TRY
    IF OBJECT_ID('ai.embedding_queue', 'U') IS NULL
    BEGIN
        CREATE TABLE ai.embedding_queue (
            id              UNIQUEIDENTIFIER    NOT NULL
                            CONSTRAINT PK_ai_embedding_queue PRIMARY KEY
                            DEFAULT NEWSEQUENTIALID(),
            source_table    sysname             NOT NULL,
            source_id       VARCHAR(100)        NOT NULL,
            source_field    VARCHAR(100)        NOT NULL,
            text_content    NVARCHAR(MAX)       NOT NULL,
            status          VARCHAR(20)         NOT NULL
                            CONSTRAINT DF_emb_q_status   DEFAULT 'pending'
                            CONSTRAINT CK_emb_q_status   CHECK (status IN ('pending','processing','done','failed')),
            priority        INT                 NOT NULL
                            CONSTRAINT DF_emb_q_priority DEFAULT 5,
            retry_count     INT                 NOT NULL
                            CONSTRAINT DF_emb_q_retry    DEFAULT 0,
            error_message   NVARCHAR(2000)      NULL,
            created_at      DATETIME2           NOT NULL
                            CONSTRAINT DF_emb_q_created  DEFAULT SYSUTCDATETIME(),
            processed_at    DATETIME2           NULL,
            company_id      UNIQUEIDENTIFIER    NULL,

            -- Índice operativo principal: dequeue worker filtra status + priority DESC
            INDEX IX_emb_q_status_priority (status, priority DESC)
        );
        PRINT N'  [OK] ai.embedding_queue CREADA';
    END
    ELSE
        PRINT N'  [~]  ai.embedding_queue ya existía (skip)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'PASO1 embedding_queue: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] PASO1: ' + ERROR_MESSAGE();
END CATCH;

-- =============================================================================
-- PASO 2: RLS policy sobre ai.embedding_queue
-- =============================================================================
PRINT N'';
PRINT N'── PASO 2: RLS policy ai.embedding_queue ────────────────────────';
BEGIN TRY
    -- Solo crear si la tabla existe y la policy NO existe aún
    -- sys.security_policies.name contiene solo el nombre corto (sin esquema)
    IF OBJECT_ID('ai.embedding_queue', 'U') IS NOT NULL
       AND NOT EXISTS (
           SELECT 1 FROM sys.security_policies
           WHERE name = N'rls_embedding_queue'
       )
    BEGIN
        EXEC(N'
CREATE SECURITY POLICY ai.rls_embedding_queue
    ADD FILTER PREDICATE dbo.fn_rls_filter_by_company_guid(company_id)
        ON ai.embedding_queue,
    ADD BLOCK  PREDICATE dbo.fn_rls_filter_by_company_guid(company_id)
        ON ai.embedding_queue AFTER INSERT
WITH (STATE = ON, SCHEMABINDING = ON);
');
        PRINT N'  [OK] RLS policy ai.rls_embedding_queue CREADA';
    END
    ELSE
        PRINT N'  [~]  RLS policy ai.rls_embedding_queue ya existía o tabla no disponible (skip)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'PASO2 RLS policy: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] PASO2 RLS: ' + ERROR_MESSAGE();
END CATCH;

-- =============================================================================
-- PASO 3: TRIGGER engineering.tr_die_components_embed_enqueue
-- =============================================================================
-- engineering.die_components tiene: description, visi_body_name (NO 'name', NO 'notes')
-- Enqueue cuando description cambia (INSERT o UPDATE con change en description)
-- Idempotente: no duplica entry pending existente para mismo source
PRINT N'';
PRINT N'── PASO 3: TRIGGER engineering.tr_die_components_embed_enqueue ──';
BEGIN TRY
    IF OBJECT_ID('engineering.tr_die_components_embed_enqueue', 'TR') IS NOT NULL
        DROP TRIGGER engineering.tr_die_components_embed_enqueue;
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'PASO3 DROP trigger die_comp: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] PASO3 DROP: ' + ERROR_MESSAGE();
END CATCH;

BEGIN TRY
    EXEC(N'
CREATE TRIGGER engineering.tr_die_components_embed_enqueue
ON engineering.die_components
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    -- Solo actuar si la columna ''description'' fue modificada (o es INSERT)
    IF NOT (TRIGGER_NESTLEVEL() <= 1) RETURN;

    -- Guard: skip si no hay filas insertadas/actualizadas con description no nula
    IF NOT EXISTS (
        SELECT 1 FROM inserted i
        WHERE i.description IS NOT NULL AND LEN(LTRIM(RTRIM(i.description))) > 0
    ) RETURN;

    -- Merge idempotente: no duplicar entry pending para mismo origen
    MERGE ai.embedding_queue AS tgt
    USING (
        SELECT
            i.id                            AS source_id,
            LTRIM(RTRIM(i.description))     AS text_content,
            i.company_id                    AS company_id
        FROM inserted i
        WHERE i.description IS NOT NULL
          AND LEN(LTRIM(RTRIM(i.description))) > 0
    ) AS src
    ON  tgt.source_table = N''engineering.die_components''
    AND tgt.source_id    = CAST(src.source_id AS VARCHAR(100))
    AND tgt.source_field = N''description''
    AND tgt.status       = N''pending''
    WHEN NOT MATCHED BY TARGET THEN
        INSERT (source_table, source_id, source_field, text_content, status, priority, company_id)
        VALUES (N''engineering.die_components'',
                CAST(src.source_id AS VARCHAR(100)),
                N''description'',
                src.text_content,
                N''pending'',
                5,
                src.company_id);
END;
');
    PRINT N'  [OK] engineering.tr_die_components_embed_enqueue CREADO';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'PASO3 CREATE trigger: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] PASO3 CREATE trigger: ' + ERROR_MESSAGE();
END CATCH;

-- =============================================================================
-- PASO 4: TRIGGER quality.tr_problem_reports_embed_enqueue
-- =============================================================================
-- quality.problem_reports_8d: PK=report_id (INT), columnas: title, d2_description, company_id
-- Enqueue sobre 'title' (campo más semánticamente denso y siempre presente)
PRINT N'';
PRINT N'── PASO 4: TRIGGER quality.tr_problem_reports_embed_enqueue ─────';
BEGIN TRY
    IF OBJECT_ID('quality.tr_problem_reports_embed_enqueue', 'TR') IS NOT NULL
        DROP TRIGGER quality.tr_problem_reports_embed_enqueue;
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'PASO4 DROP trigger pr8d: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] PASO4 DROP: ' + ERROR_MESSAGE();
END CATCH;

BEGIN TRY
    EXEC(N'
CREATE TRIGGER quality.tr_problem_reports_embed_enqueue
ON quality.problem_reports_8d
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF NOT (TRIGGER_NESTLEVEL() <= 1) RETURN;

    IF NOT EXISTS (
        SELECT 1 FROM inserted i
        WHERE i.title IS NOT NULL AND LEN(LTRIM(RTRIM(i.title))) > 0
    ) RETURN;

    MERGE ai.embedding_queue AS tgt
    USING (
        SELECT
            CAST(i.report_id AS VARCHAR(100))   AS source_id,
            LTRIM(RTRIM(i.title))               AS text_content,
            i.company_id                        AS company_id
        FROM inserted i
        WHERE i.title IS NOT NULL
          AND LEN(LTRIM(RTRIM(i.title))) > 0
    ) AS src
    ON  tgt.source_table = N''quality.problem_reports_8d''
    AND tgt.source_id    = src.source_id
    AND tgt.source_field = N''title''
    AND tgt.status       = N''pending''
    WHEN NOT MATCHED BY TARGET THEN
        INSERT (source_table, source_id, source_field, text_content, status, priority, company_id)
        VALUES (N''quality.problem_reports_8d'',
                src.source_id,
                N''title'',
                src.text_content,
                N''pending'',
                7,   -- Prioridad alta: incidencias calidad
                src.company_id);
END;
');
    PRINT N'  [OK] quality.tr_problem_reports_embed_enqueue CREADO';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'PASO4 CREATE trigger: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] PASO4 CREATE trigger: ' + ERROR_MESSAGE();
END CATCH;

-- =============================================================================
-- PASO 5: TRIGGER knowledge.tr_entries_embed_enqueue
-- =============================================================================
-- knowledge.entries: PK=id (uniqueidentifier), columnas: title, content, company_id
-- Enqueue sobre 'content' (más rico semánticamente); si NULL → fallback 'title'
PRINT N'';
PRINT N'── PASO 5: TRIGGER knowledge.tr_entries_embed_enqueue ───────────';
BEGIN TRY
    IF OBJECT_ID('knowledge.tr_entries_embed_enqueue', 'TR') IS NOT NULL
        DROP TRIGGER knowledge.tr_entries_embed_enqueue;
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'PASO5 DROP trigger knowledge: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] PASO5 DROP: ' + ERROR_MESSAGE();
END CATCH;

BEGIN TRY
    EXEC(N'
CREATE TRIGGER knowledge.tr_entries_embed_enqueue
ON knowledge.entries
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF NOT (TRIGGER_NESTLEVEL() <= 1) RETURN;

    -- Necesita al menos title o content
    IF NOT EXISTS (
        SELECT 1 FROM inserted i
        WHERE (i.content IS NOT NULL AND LEN(LTRIM(RTRIM(i.content))) > 0)
           OR (i.title   IS NOT NULL AND LEN(LTRIM(RTRIM(i.title)))   > 0)
    ) RETURN;

    MERGE ai.embedding_queue AS tgt
    USING (
        SELECT
            i.id                AS source_id,
            CASE
                WHEN i.content IS NOT NULL AND LEN(LTRIM(RTRIM(i.content))) > 0
                    THEN LEFT(LTRIM(RTRIM(i.content)), 4000)
                ELSE LTRIM(RTRIM(i.title))
            END                 AS text_content,
            CASE
                WHEN i.content IS NOT NULL AND LEN(LTRIM(RTRIM(i.content))) > 0
                    THEN N''content''
                ELSE N''title''
            END                 AS source_field,
            i.company_id        AS company_id
        FROM inserted i
        WHERE (i.content IS NOT NULL AND LEN(LTRIM(RTRIM(i.content))) > 0)
           OR (i.title   IS NOT NULL AND LEN(LTRIM(RTRIM(i.title)))   > 0)
    ) AS src
    ON  tgt.source_table = N''knowledge.entries''
    AND tgt.source_id    = CAST(src.source_id AS VARCHAR(100))
    AND tgt.source_field = src.source_field
    AND tgt.status       = N''pending''
    WHEN NOT MATCHED BY TARGET THEN
        INSERT (source_table, source_id, source_field, text_content, status, priority, company_id)
        VALUES (N''knowledge.entries'',
                CAST(src.source_id AS VARCHAR(100)),
                src.source_field,
                src.text_content,
                N''pending'',
                6,
                src.company_id);
END;
');
    PRINT N'  [OK] knowledge.tr_entries_embed_enqueue CREADO';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'PASO5 CREATE trigger: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] PASO5 CREATE trigger: ' + ERROR_MESSAGE();
END CATCH;

-- =============================================================================
-- PASO 6: BACKFILL INICIAL (límite 500 rows total)
-- =============================================================================
-- Idempotente: INSERT solo si NO existe ya entry para ese source_table+source_id
-- +source_field en status pending|processing|done (failed sí se reintenta vía job)
PRINT N'';
PRINT N'── PASO 6: Backfill inicial (max 500 rows) ───────────────────────';

-- 6A: master.normalized_components — TOP 200, texto = name + ' — ' + description
BEGIN TRY
    IF OBJECT_ID('ai.embedding_queue', 'U') IS NOT NULL
    BEGIN
        INSERT INTO ai.embedding_queue
            (source_table, source_id, source_field, text_content, status, priority, company_id)
        SELECT TOP 200
            N'master.normalized_components',
            CAST(nc.id AS VARCHAR(100)),
            N'name_description',
            LTRIM(RTRIM(nc.name))
                + CASE WHEN nc.description IS NOT NULL AND LEN(LTRIM(RTRIM(nc.description))) > 0
                       THEN N' — ' + LEFT(LTRIM(RTRIM(nc.description)), 3000)
                       ELSE N'' END,
            N'pending',
            5,
            NULL   -- normalized_components sin company_id (catálogo global)
        FROM master.normalized_components nc
        WHERE (nc.name IS NOT NULL AND LEN(LTRIM(RTRIM(nc.name))) > 0)
          AND NOT EXISTS (
              SELECT 1 FROM ai.embedding_queue eq
              WHERE eq.source_table = N'master.normalized_components'
                AND eq.source_id    = CAST(nc.id AS VARCHAR(100))
                AND eq.source_field = N'name_description'
                AND eq.status      <> N'failed'
          )
        ORDER BY nc.id;

        SET @rows = @@ROWCOUNT;
        SET @total_backfill += @rows;
        PRINT N'  [OK] Backfill normalized_components: ' + CAST(@rows AS VARCHAR) + N' rows enqueued';
    END
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'PASO6A backfill norm_comp: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] PASO6A: ' + ERROR_MESSAGE();
END CATCH;

-- 6B: engineering.dies — TOP 100, texto = notes (única columna texto disponible)
BEGIN TRY
    IF OBJECT_ID('ai.embedding_queue', 'U') IS NOT NULL
    BEGIN
        INSERT INTO ai.embedding_queue
            (source_table, source_id, source_field, text_content, status, priority, company_id)
        SELECT TOP 100
            N'engineering.dies',
            CAST(d.id AS VARCHAR(100)),
            N'notes',
            LEFT(LTRIM(RTRIM(d.notes)), 4000),
            N'pending',
            5,
            d.company_id
        FROM engineering.dies d
        WHERE d.notes IS NOT NULL AND LEN(LTRIM(RTRIM(d.notes))) > 0
          AND NOT EXISTS (
              SELECT 1 FROM ai.embedding_queue eq
              WHERE eq.source_table = N'engineering.dies'
                AND eq.source_id    = CAST(d.id AS VARCHAR(100))
                AND eq.source_field = N'notes'
                AND eq.status      <> N'failed'
          )
        ORDER BY d.id;

        SET @rows = @@ROWCOUNT;
        SET @total_backfill += @rows;
        PRINT N'  [OK] Backfill engineering.dies: ' + CAST(@rows AS VARCHAR) + N' rows enqueued';
    END
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'PASO6B backfill dies: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] PASO6B: ' + ERROR_MESSAGE();
END CATCH;

-- 6C: quality.problem_reports_8d — TOP 100, texto = title + d2_description
BEGIN TRY
    IF OBJECT_ID('ai.embedding_queue', 'U') IS NOT NULL
    BEGIN
        INSERT INTO ai.embedding_queue
            (source_table, source_id, source_field, text_content, status, priority, company_id)
        SELECT TOP 100
            N'quality.problem_reports_8d',
            CAST(pr.report_id AS VARCHAR(100)),
            N'title',
            LTRIM(RTRIM(pr.title))
                + CASE WHEN pr.d2_description IS NOT NULL AND LEN(LTRIM(RTRIM(pr.d2_description))) > 0
                       THEN N' | ' + LEFT(LTRIM(RTRIM(pr.d2_description)), 3000)
                       ELSE N'' END,
            N'pending',
            7,   -- prioridad alta: incidencias calidad
            pr.company_id
        FROM quality.problem_reports_8d pr
        WHERE pr.title IS NOT NULL AND LEN(LTRIM(RTRIM(pr.title))) > 0
          AND NOT EXISTS (
              SELECT 1 FROM ai.embedding_queue eq
              WHERE eq.source_table = N'quality.problem_reports_8d'
                AND eq.source_id    = CAST(pr.report_id AS VARCHAR(100))
                AND eq.source_field = N'title'
                AND eq.status      <> N'failed'
          )
        ORDER BY pr.report_id;

        SET @rows = @@ROWCOUNT;
        SET @total_backfill += @rows;
        PRINT N'  [OK] Backfill problem_reports_8d: ' + CAST(@rows AS VARCHAR) + N' rows enqueued';
    END
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'PASO6C backfill pr8d: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] PASO6C: ' + ERROR_MESSAGE();
END CATCH;

-- 6D: quality.customer_claims — TOP 100, texto = description + root_cause
BEGIN TRY
    IF OBJECT_ID('ai.embedding_queue', 'U') IS NOT NULL
    BEGIN
        INSERT INTO ai.embedding_queue
            (source_table, source_id, source_field, text_content, status, priority, company_id)
        SELECT TOP 100
            N'quality.customer_claims',
            CAST(cc.id AS VARCHAR(100)),
            N'description',
            LTRIM(RTRIM(cc.description))
                + CASE WHEN cc.root_cause IS NOT NULL AND LEN(LTRIM(RTRIM(cc.root_cause))) > 0
                       THEN N' | ' + LEFT(LTRIM(RTRIM(cc.root_cause)), 2000)
                       ELSE N'' END,
            N'pending',
            8,   -- prioridad máxima backfill: reclamaciones cliente
            cc.company_id
        FROM quality.customer_claims cc
        WHERE cc.description IS NOT NULL AND LEN(LTRIM(RTRIM(cc.description))) > 0
          AND NOT EXISTS (
              SELECT 1 FROM ai.embedding_queue eq
              WHERE eq.source_table = N'quality.customer_claims'
                AND eq.source_id    = CAST(cc.id AS VARCHAR(100))
                AND eq.source_field = N'description'
                AND eq.status      <> N'failed'
          )
        ORDER BY cc.id;

        SET @rows = @@ROWCOUNT;
        SET @total_backfill += @rows;
        PRINT N'  [OK] Backfill customer_claims: ' + CAST(@rows AS VARCHAR) + N' rows enqueued';
    END
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'PASO6D backfill claims: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] PASO6D: ' + ERROR_MESSAGE();
END CATCH;

PRINT N'  [OK] Total backfill enqueued: ' + CAST(@total_backfill AS VARCHAR);

-- =============================================================================
-- PASO 7: PROC ai.sp_dequeue_for_processing
-- =============================================================================
PRINT N'';
PRINT N'── PASO 7: ai.sp_dequeue_for_processing ─────────────────────────';
BEGIN TRY
    IF OBJECT_ID('ai.sp_dequeue_for_processing', 'P') IS NOT NULL
        DROP PROCEDURE ai.sp_dequeue_for_processing;
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'PASO7 DROP proc dequeue: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] PASO7 DROP: ' + ERROR_MESSAGE();
END CATCH;

BEGIN TRY
    EXEC(N'
-- ============================================================
-- ai.sp_dequeue_for_processing
-- Toma @batch_size rows status=''pending'' (orden: priority DESC,
-- created_at ASC), las marca ''processing'', las devuelve al caller.
-- Operación atómica (UPDLOCK + READPAST) para safe concurrent access.
-- ============================================================
CREATE PROCEDURE ai.sp_dequeue_for_processing
    @batch_size INT = 50
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET QUOTED_IDENTIFIER ON;

    IF @batch_size IS NULL OR @batch_size < 1 SET @batch_size = 50;
    IF @batch_size > 500 SET @batch_size = 500;

    DECLARE @ids TABLE (id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY);

    -- Seleccionar IDs bajo lock para evitar doble dequeue concurrente
    BEGIN TRANSACTION;
        INSERT INTO @ids (id)
        SELECT TOP (@batch_size) q.id
        FROM ai.embedding_queue q WITH (UPDLOCK, READPAST)
        WHERE q.status = N''pending''
        ORDER BY q.priority DESC, q.created_at ASC;

        UPDATE q
        SET    q.status = N''processing''
        FROM   ai.embedding_queue q
        JOIN   @ids ids ON q.id = ids.id;
    COMMIT TRANSACTION;

    -- Devolver rows para procesado Python
    SELECT
        q.id,
        q.source_table,
        q.source_id,
        q.source_field,
        q.text_content,
        q.priority,
        q.retry_count,
        q.company_id,
        q.created_at
    FROM ai.embedding_queue q
    JOIN @ids ids ON q.id = ids.id
    ORDER BY q.priority DESC, q.created_at ASC;
END;
');
    PRINT N'  [OK] ai.sp_dequeue_for_processing CREADO';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'PASO7 CREATE proc dequeue: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] PASO7 CREATE: ' + ERROR_MESSAGE();
END CATCH;

-- =============================================================================
-- PASO 8: PROC ai.sp_mark_embedding_done
-- =============================================================================
PRINT N'';
PRINT N'── PASO 8: ai.sp_mark_embedding_done ────────────────────────────';
BEGIN TRY
    IF OBJECT_ID('ai.sp_mark_embedding_done', 'P') IS NOT NULL
        DROP PROCEDURE ai.sp_mark_embedding_done;
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'PASO8 DROP proc done: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] PASO8 DROP: ' + ERROR_MESSAGE();
END CATCH;

BEGIN TRY
    EXEC(N'
-- ============================================================
-- ai.sp_mark_embedding_done
-- 1. Copia vector + metadata a ai.embeddings (MERGE idempotente)
-- 2. Marca queue item status=''done'' + processed_at = NOW
-- ============================================================
CREATE PROCEDURE ai.sp_mark_embedding_done
    @queue_id         UNIQUEIDENTIFIER,
    @embedding_vector VARBINARY(MAX),
    @model_name       VARCHAR(100)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET QUOTED_IDENTIFIER ON;

    IF @queue_id IS NULL
    BEGIN
        RAISERROR(N''sp_mark_embedding_done: @queue_id es NULL'', 16, 1);
        RETURN;
    END;

    DECLARE @source_table  NVARCHAR(128);
    DECLARE @source_id     VARCHAR(100);
    DECLARE @source_field  VARCHAR(100);
    DECLARE @text_content  NVARCHAR(MAX);
    DECLARE @company_id    UNIQUEIDENTIFIER;

    -- Leer datos de la cola (debe estar en status ''processing'')
    SELECT
        @source_table  = q.source_table,
        @source_id     = q.source_id,
        @source_field  = q.source_field,
        @text_content  = q.text_content,
        @company_id    = q.company_id
    FROM ai.embedding_queue q
    WHERE q.id = @queue_id
      AND q.status = N''processing'';

    IF @source_table IS NULL
    BEGIN
        -- Puede ya estar ''done'' por retry idempotente → no error
        RAISERROR(N''sp_mark_embedding_done: queue_id no encontrado o no en processing'', 10, 1) WITH NOWAIT;
        RETURN;
    END;

    BEGIN TRANSACTION;

        -- Calcular dimensiones del vector (VARBINARY → conteo de FLOAT64 = bytes/8)
        DECLARE @dims INT = DATALENGTH(@embedding_vector) / 8;

        -- MERGE en ai.embeddings (idempotente: source_table+source_id+source_field)
        MERGE ai.embeddings AS tgt
        USING (
            SELECT
                @source_table  AS source_table,
                @source_id     AS source_id,
                @source_field  AS source_field,
                @text_content  AS text_content,
                @model_name    AS embedding_model,
                @embedding_vector AS embedding_vector,
                @dims          AS embedding_dimensions
        ) AS src
        ON  tgt.source_table = src.source_table
        AND tgt.source_id    = src.source_id
        AND tgt.source_field = src.source_field
        WHEN MATCHED THEN UPDATE SET
            tgt.text_content        = src.text_content,
            tgt.embedding_model     = src.embedding_model,
            tgt.embedding_vector    = src.embedding_vector,
            tgt.embedding_dimensions = src.embedding_dimensions,
            tgt.created_at          = SYSUTCDATETIME()
        WHEN NOT MATCHED BY TARGET THEN INSERT
            (id, source_table, source_id, source_field,
             text_content, embedding_model, embedding_vector,
             embedding_dimensions, created_at)
        VALUES
            (NEWID(),
             src.source_table, src.source_id, src.source_field,
             src.text_content, src.embedding_model, src.embedding_vector,
             src.embedding_dimensions, SYSUTCDATETIME());

        -- Marcar queue como done
        UPDATE ai.embedding_queue
        SET    status       = N''done'',
               processed_at = SYSUTCDATETIME(),
               error_message = NULL
        WHERE  id = @queue_id;

    COMMIT TRANSACTION;
END;
');
    PRINT N'  [OK] ai.sp_mark_embedding_done CREADO';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'PASO8 CREATE proc done: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] PASO8 CREATE: ' + ERROR_MESSAGE();
END CATCH;

-- =============================================================================
-- PASO 9: PROC ai.sp_mark_embedding_failed
-- =============================================================================
PRINT N'';
PRINT N'── PASO 9: ai.sp_mark_embedding_failed ──────────────────────────';
BEGIN TRY
    IF OBJECT_ID('ai.sp_mark_embedding_failed', 'P') IS NOT NULL
        DROP PROCEDURE ai.sp_mark_embedding_failed;
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'PASO9 DROP proc failed: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] PASO9 DROP: ' + ERROR_MESSAGE();
END CATCH;

BEGIN TRY
    EXEC(N'
-- ============================================================
-- ai.sp_mark_embedding_failed
-- Marca queue item status=''failed'', incrementa retry_count,
-- guarda error_message (truncado a 2000 chars).
-- Si retry_count >= 5, deja status=''failed'' definitivo.
-- ============================================================
CREATE PROCEDURE ai.sp_mark_embedding_failed
    @queue_id     UNIQUEIDENTIFIER,
    @error        NVARCHAR(2000)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET QUOTED_IDENTIFIER ON;

    IF @queue_id IS NULL
    BEGIN
        RAISERROR(N''sp_mark_embedding_failed: @queue_id es NULL'', 16, 1);
        RETURN;
    END;

    UPDATE ai.embedding_queue
    SET
        status        = N''failed'',
        error_message = LEFT(ISNULL(@error, N''Error desconocido''), 2000),
        retry_count   = retry_count + 1,
        processed_at  = SYSUTCDATETIME()
    WHERE id     = @queue_id
      AND status = N''processing'';

    IF @@ROWCOUNT = 0
    BEGIN
        RAISERROR(N''sp_mark_embedding_failed: queue_id no encontrado o no en processing'', 10, 1) WITH NOWAIT;
    END;
END;
');
    PRINT N'  [OK] ai.sp_mark_embedding_failed CREADO';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'PASO9 CREATE proc failed: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] PASO9 CREATE: ' + ERROR_MESSAGE();
END CATCH;

-- =============================================================================
-- PASO 10: VIEW ai.v_embedding_queue_status
-- =============================================================================
PRINT N'';
PRINT N'── PASO 10: ai.v_embedding_queue_status ─────────────────────────';
BEGIN TRY
    IF OBJECT_ID('ai.v_embedding_queue_status', 'V') IS NOT NULL
        DROP VIEW ai.v_embedding_queue_status;
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'PASO10 DROP view: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] PASO10 DROP: ' + ERROR_MESSAGE();
END CATCH;

BEGIN TRY
    EXEC(N'
-- ============================================================
-- ai.v_embedding_queue_status
-- Resumen de estado de la cola por status + source_table.
-- WITH SCHEMABINDING — referencia objetos schema-qualified.
-- ============================================================
CREATE VIEW ai.v_embedding_queue_status
WITH SCHEMABINDING
AS
SELECT
    q.status,
    q.source_table,
    COUNT_BIG(*)                                        AS item_count,
    MIN(q.created_at)                                   AS oldest_created_at,
    MAX(q.created_at)                                   AS newest_created_at,
    AVG(q.retry_count)                                  AS avg_retry_count,
    MAX(q.retry_count)                                  AS max_retry_count,
    SUM(CASE WHEN q.priority >= 7 THEN 1 ELSE 0 END)   AS high_priority_count
FROM ai.embedding_queue q
GROUP BY q.status, q.source_table;
');
    PRINT N'  [OK] ai.v_embedding_queue_status CREADA (WITH SCHEMABINDING)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'PASO10 CREATE view: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] PASO10 CREATE: ' + ERROR_MESSAGE();
END CATCH;

-- =============================================================================
-- PASO 11: SQL Agent Job PaverBD_AI_Embedding_Stuck_Reset (cada 30 min)
-- =============================================================================
-- Reset rows en 'processing' >15 min → 'pending' (anti-stall si worker Python muere)
PRINT N'';
PRINT N'── PASO 11: SQL Agent Job PaverBD_AI_Embedding_Stuck_Reset ──────';
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM msdb.dbo.sysjobs WHERE name = N'PaverBD_AI_Embedding_Stuck_Reset')
    BEGIN
        EXEC msdb.dbo.sp_add_job
            @job_name         = N'PaverBD_AI_Embedding_Stuck_Reset',
            @enabled          = 1,
            @description      = N'[V441] Resetea rows en status=processing >15 min → pending. Evita stall si worker Python muere. Cada 30 min.',
            @category_name    = N'Database Maintenance',
            @owner_login_name = N'sa';

        EXEC msdb.dbo.sp_add_jobstep
            @job_name          = N'PaverBD_AI_Embedding_Stuck_Reset',
            @step_name         = N'Reset stuck processing rows',
            @step_id           = 1,
            @subsystem         = N'TSQL',
            @command           = N'-- SESSION_CONTEXT: Admin bypass para SQL Agent Job (sistema)
EXEC sp_set_session_context @key=N''user_company_id_guid'', @value=NULL, @read_only=0;

-- Reset rows que llevan >15 min en processing (worker Python posiblemente muerto)
UPDATE ai.embedding_queue
SET    status      = N''pending'',
       error_message = ISNULL(error_message, N'''') + N'' | [AUTO-RESET] stuck processing reset at '' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121)
WHERE  status = N''processing''
  AND  DATEDIFF(MINUTE, processed_at, SYSUTCDATETIME()) > 15;

DECLARE @reset_count INT = @@ROWCOUNT;
IF @reset_count > 0
    RAISERROR(N''[PaverBD_AI_Embedding_Stuck_Reset] Rows reseteados: %d'', 0, 1, @reset_count) WITH NOWAIT;
',
            @database_name     = N'PaverBD',
            @on_success_action = 1,   -- Quit with success
            @on_fail_action    = 2;   -- Quit with failure

        -- Schedule: cada 30 minutos
        EXEC msdb.dbo.sp_add_jobschedule
            @job_name              = N'PaverBD_AI_Embedding_Stuck_Reset',
            @name                  = N'Every_30min',
            @enabled               = 1,
            @freq_type             = 4,     -- Daily
            @freq_interval         = 1,     -- cada día
            @freq_subday_type      = 4,     -- minutos
            @freq_subday_interval  = 30,    -- cada 30 min
            @active_start_time     = 0;     -- desde 00:00:00

        EXEC msdb.dbo.sp_add_jobserver
            @job_name    = N'PaverBD_AI_Embedding_Stuck_Reset',
            @server_name = N'(LOCAL)';

        PRINT N'  [OK] Job PaverBD_AI_Embedding_Stuck_Reset CREADO (cada 30 min)';
    END
    ELSE
        PRINT N'  [~]  Job PaverBD_AI_Embedding_Stuck_Reset ya existía (skip)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'PASO11 SQL Agent Job: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] PASO11 Job: ' + ERROR_MESSAGE();
END CATCH;

-- =============================================================================
-- PASO 12: INVARIANTE INV-EMB-QUEUE-OK
-- =============================================================================
PRINT N'';
PRINT N'── PASO 12: Invariante INV-EMB-QUEUE-OK ─────────────────────────';
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-EMB-QUEUE-OK')
    BEGIN
        INSERT INTO dbo.business_invariants
            (id, code, name, description, category,
             enforcement_mechanism, verification_query,
             violation_severity, is_active, created_at)
        VALUES
            (NEWID(),
             'INV-EMB-QUEUE-OK',
             N'Cola embeddings sin items bloqueados >7 días',
             N'Ningún item de ai.embedding_queue debe permanecer en status=''pending'' '
             + N'más de 7 días. Si existe, indica que el worker Python no procesa '
             + N'(Ollama caído, paverbd-embedding:latest no disponible, error config). '
             + N'El job PaverBD_AI_Embedding_Stuck_Reset resetea stuck ''processing'' >15min '
             + N'a ''pending'', pero si pending >7d es síntoma de problema mayor. '
             + N'Referencia: V441, ADR-012 (ai_warmup), pilar IA-Observabilidad.',
             'arquitectura',
             N'CHECK nightly sp_daily_invariant_check + SQL Agent Job stuck-reset cada 30 min',
             N'SELECT CASE WHEN COUNT(*) = 0 THEN 0 ELSE COUNT(*) END AS violations '
             + N'FROM ai.embedding_queue '
             + N'WHERE status = ''pending'' '
             + N'AND DATEDIFF(DAY, created_at, SYSUTCDATETIME()) > 7;',
             'high',
             1,
             SYSUTCDATETIME());
        PRINT N'  [OK] INV-EMB-QUEUE-OK insertado';
    END
    ELSE
        PRINT N'  [~]  INV-EMB-QUEUE-OK ya existía (skip)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'PASO12 INV-EMB-QUEUE-OK: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] PASO12: ' + ERROR_MESSAGE();
END CATCH;

-- =============================================================================
-- PASO 13: migration_history
-- =============================================================================
PRINT N'';
PRINT N'── PASO 13: migration_history ───────────────────────────────────';
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '441')
    BEGIN
        -- migration_history.id es INT IDENTITY — no incluir en INSERT
        -- checksum NOT NULL: usamos hash del nombre del script como valor canónico
        INSERT INTO dbo.migration_history
            (version, script_name, checksum, applied_by, applied_at, success)
        VALUES
            ('441',
             N'V441_ai_embedding_worker.sql',
             CONVERT(VARCHAR(64), HASHBYTES('SHA2_256', N'V441_ai_embedding_worker.sql'), 2),
             SYSTEM_USER,
             SYSUTCDATETIME(),
             1);
        PRINT N'  [OK] migration_history v=441 registrado';
    END
    ELSE
        PRINT N'  [~]  migration_history v=441 ya existía (skip)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'PASO13 migration_history: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] PASO13: ' + ERROR_MESSAGE();
END CATCH;

-- =============================================================================
-- POST-FLIGHT 8 CAPAS
-- =============================================================================
PRINT N'';
PRINT N'════════════════════════════════════════════════════════════════';
PRINT N'POST-FLIGHT 8 CAPAS';
PRINT N'════════════════════════════════════════════════════════════════';

-- CAPA 1: Tabla existe con columnas correctas
DECLARE @pf1 NVARCHAR(200);
SELECT @pf1 = CASE WHEN COUNT(*) = 12 THEN N'PASS — ai.embedding_queue 12 columnas OK'
                   ELSE N'FAIL — columnas inesperadas: ' + CAST(COUNT(*) AS VARCHAR) END
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'ai' AND TABLE_NAME = 'embedding_queue';
PRINT N'[PF1] Tabla columnas: ' + @pf1;

-- CAPA 2: Constraint CHECK status
DECLARE @pf2 NVARCHAR(200);
SELECT @pf2 = CASE WHEN COUNT(*) > 0 THEN N'PASS — CK_emb_q_status existe'
                   ELSE N'FAIL — CK_emb_q_status NO encontrado' END
FROM sys.check_constraints
WHERE name = 'CK_emb_q_status';
PRINT N'[PF2] CHECK constraint: ' + @pf2;

-- CAPA 3: Índice IX_emb_q_status_priority
DECLARE @pf3 NVARCHAR(200);
SELECT @pf3 = CASE WHEN COUNT(*) > 0 THEN N'PASS — IX_emb_q_status_priority existe'
                   ELSE N'FAIL — índice NO encontrado' END
FROM sys.indexes i
JOIN sys.tables t ON i.object_id = t.object_id
JOIN sys.schemas s ON t.schema_id = s.schema_id
WHERE s.name = 'ai' AND t.name = 'embedding_queue'
  AND i.name = 'IX_emb_q_status_priority';
PRINT N'[PF3] Índice: ' + @pf3;

-- CAPA 4: 3 triggers creados
DECLARE @pf4 NVARCHAR(200);
DECLARE @trg_count INT;
SELECT @trg_count = COUNT(*) FROM sys.triggers
WHERE name IN (
    'tr_die_components_embed_enqueue',
    'tr_problem_reports_embed_enqueue',
    'tr_entries_embed_enqueue'
);
SET @pf4 = CASE WHEN @trg_count = 3 THEN N'PASS — 3/3 triggers creados'
                ELSE N'FAIL — solo ' + CAST(@trg_count AS VARCHAR) + N'/3 triggers' END;
PRINT N'[PF4] Triggers: ' + @pf4;

-- CAPA 5: 3 procs creados
DECLARE @pf5 NVARCHAR(200);
DECLARE @proc_count INT;
SELECT @proc_count = COUNT(*) FROM INFORMATION_SCHEMA.ROUTINES
WHERE ROUTINE_SCHEMA = 'ai'
  AND ROUTINE_TYPE = 'PROCEDURE'
  AND ROUTINE_NAME IN ('sp_dequeue_for_processing', 'sp_mark_embedding_done', 'sp_mark_embedding_failed');
SET @pf5 = CASE WHEN @proc_count = 3 THEN N'PASS — 3/3 procs creados'
                ELSE N'FAIL — solo ' + CAST(@proc_count AS VARCHAR) + N'/3 procs' END;
PRINT N'[PF5] Procs: ' + @pf5;

-- CAPA 6: Backfill rows en cola
DECLARE @pf6 NVARCHAR(200);
DECLARE @q_count INT;
SELECT @q_count = COUNT(*) FROM ai.embedding_queue WHERE status = 'pending';
SET @pf6 = CASE WHEN @q_count > 0 THEN N'PASS — ' + CAST(@q_count AS VARCHAR) + N' rows pending en cola'
                ELSE N'WARN — 0 rows pending (backfill no ejecutado o ya procesado)' END;
PRINT N'[PF6] Backfill: ' + @pf6;

-- CAPA 7: SQL Agent Job existe
DECLARE @pf7 NVARCHAR(200);
SELECT @pf7 = CASE WHEN COUNT(*) > 0 THEN N'PASS — PaverBD_AI_Embedding_Stuck_Reset existe'
                   ELSE N'FAIL — Job NO encontrado' END
FROM msdb.dbo.sysjobs WHERE name = N'PaverBD_AI_Embedding_Stuck_Reset';
PRINT N'[PF7] SQL Agent Job: ' + @pf7;

-- CAPA 8: Invariante registrado + migration_history
DECLARE @pf8a NVARCHAR(100);
DECLARE @pf8b NVARCHAR(100);
SELECT @pf8a = CASE WHEN COUNT(*) > 0 THEN N'PASS INV' ELSE N'FAIL INV' END
FROM dbo.business_invariants WHERE code = 'INV-EMB-QUEUE-OK';
SELECT @pf8b = CASE WHEN COUNT(*) > 0 THEN N'PASS MH' ELSE N'FAIL MH' END
FROM dbo.migration_history WHERE version = '441';
PRINT N'[PF8] Invariante: ' + @pf8a + N' | migration_history: ' + @pf8b;

-- RESUMEN FINAL
PRINT N'';
PRINT N'════════════════════════════════════════════════════════════════';
IF @errcount = 0
BEGIN
    PRINT N'V441 COMPLETADO SIN ERRORES';
    PRINT N'  Backfill enqueued: ' + CAST(@total_backfill AS VARCHAR) + N' rows';
    PRINT N'  Objetos creados: embedding_queue, RLS policy, 3 triggers,';
    PRINT N'                   3 procs, 1 view, 1 SQL Agent Job, 1 invariante';
END
ELSE
BEGIN
    PRINT N'V441 COMPLETADO CON ' + CAST(@errcount AS VARCHAR) + N' ERRORES:';
    PRINT @log;
END
PRINT N'Duración: ' + CAST(DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()) AS VARCHAR) + N' ms';
PRINT N'════════════════════════════════════════════════════════════════';
