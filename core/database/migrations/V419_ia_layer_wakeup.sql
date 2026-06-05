-- =============================================================================
-- V419 — IA Layer Wakeup: sync ai.models + embeddings + warmup + index scanner
-- =============================================================================
-- Objetivos:
--   1. MERGE ai.models con los 8 modelos Ollama reales descubiertos en manifests
--   2. CREATE ai.embeddings (vector DB placeholder, idempotente)
--   3. CREATE ai.ai_warmup_models con 8 modelos + prioridades (ADR-012)
--   4. CREATE ai.index_drop_proposals (worker O-01 HITL nocturno)
--   5. CREATE PROC ai.sp_scan_unused_indexes (candidatos índices zombies)
--   6. SQL Agent Job PaverBD_AI_Index_Drop_Scanner (03:00 diario)
--   7. Invariantes: INV-AI-WARMUP-8, INV-AI-EMB-EXIST, INV-AI-IDXDROP, INV-AI-MODELS-8
--   8. migration_history INSERT idempotente
--
-- IDEMPOTENTE. Patrón TRY/CATCH + @errcount + @log.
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

DECLARE @start   datetime2    = SYSUTCDATETIME();
DECLARE @errcount INT         = 0;
DECLARE @log     NVARCHAR(MAX) = N'';

PRINT N'════════════════════════════════════════════════════════════';
PRINT N'V419 START ' + CONVERT(VARCHAR(30), @start, 121);
PRINT N'Objetivo: IA Layer Wakeup — ai.models sync + embeddings + warmup + index scanner';
PRINT N'════════════════════════════════════════════════════════════';

-- ─── PASO 1: MERGE ai.models — 8 modelos Ollama reales ───────────────────────
-- Modelos descubiertos en F:\PaverOS\ai\ollama\models\manifests\...
-- model_family = 'ollama', is_active = 1
-- capability: chat / code / embedding / vision
PRINT N'';
PRINT N'── PASO 1: MERGE ai.models ──────────────────────────────────';
BEGIN TRY
    MERGE ai.models AS tgt
    USING (
        VALUES
          (N'qwen2.5:72b',            N'ollama', N'72b',  N'chat',      N'http://localhost:11434', 32768, 0.1, 120, 1, N'Qwen2.5 72B — reasoning/chat de propósito general',      0),
          (N'qwen2.5-coder:7b',       N'ollama', N'7b',   N'code',      N'http://localhost:11434', 16384, 0.0, 60,  1, N'Qwen2.5-Coder 7B — generación y revisión de código SQL', 0),
          (N'mistral:7b',             N'ollama', N'7b',   N'chat',      N'http://localhost:11434', 8192,  0.2, 60,  1, N'Mistral 7B — chat rápido y clasificación',                0),
          (N'llama3.2-vision:latest', N'ollama', N'11b',  N'vision',    N'http://localhost:11434', 8192,  0.1, 120, 1, N'Llama 3.2 Vision — análisis imágenes recambios/defectos', 0),
          (N'paverbd-experts:7b',     N'ollama', N'7b',   N'chat',      N'http://localhost:11434', 8192,  0.1, 90,  1, N'PaverBD-Experts 7B — dominio industrial Páver',           0),
          (N'paverbd-experts:7b-v3.1',N'ollama', N'7b',   N'chat',      N'http://localhost:11434', 8192,  0.1, 90,  1, N'PaverBD-Experts 7B v3.1 — versión mejorada dominio',      0),
          (N'paverbd-unified:72b',    N'ollama', N'72b',  N'chat',      N'http://localhost:11434', 32768, 0.1, 180, 1, N'PaverBD-Unified 72B — modelo maestro multi-dominio',      0),
          (N'paverbd-vision:11b',     N'ollama', N'11b',  N'vision',    N'http://localhost:11434', 8192,  0.1, 120, 1, N'PaverBD-Vision 11B — visión artificial taller',           0)
    ) AS src (model_name, model_family, model_size, capability, ollama_endpoint,
              max_context, temperature, timeout_seconds, is_active, description, is_default)
    ON tgt.model_name = src.model_name
    WHEN MATCHED THEN UPDATE SET
        tgt.model_family     = src.model_family,
        tgt.model_size       = src.model_size,
        tgt.capability       = src.capability,
        tgt.ollama_endpoint  = src.ollama_endpoint,
        tgt.max_context      = src.max_context,
        tgt.temperature      = src.temperature,
        tgt.timeout_seconds  = src.timeout_seconds,
        tgt.is_active        = src.is_active,
        tgt.description      = src.description,
        tgt.modified_at      = SYSUTCDATETIME(),
        tgt.modified_by      = SUSER_SNAME()
    WHEN NOT MATCHED BY TARGET THEN INSERT
        (id, model_name, model_family, model_size, capability, ollama_endpoint,
         max_context, temperature, timeout_seconds, is_active, description, is_default,
         created_at, created_by)
    VALUES
        (NEWID(), src.model_name, src.model_family, src.model_size, src.capability,
         src.ollama_endpoint, src.max_context, src.temperature, src.timeout_seconds,
         src.is_active, src.description, src.is_default,
         SYSUTCDATETIME(), SUSER_SNAME());

    DECLARE @merged_models INT = @@ROWCOUNT;
    PRINT N'  [OK] ai.models MERGE completo. Filas afectadas: ' + CAST(@merged_models AS VARCHAR(10));
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'PASO1 ai.models MERGE: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] PASO1 ai.models: ' + ERROR_MESSAGE();
END CATCH;

-- ─── PASO 2: CREATE ai.embeddings ────────────────────────────────────────────
PRINT N'';
PRINT N'── PASO 2: CREATE ai.embeddings ────────────────────────────';
BEGIN TRY
    IF NOT EXISTS (
        SELECT 1 FROM INFORMATION_SCHEMA.TABLES
        WHERE TABLE_SCHEMA = 'ai' AND TABLE_NAME = 'embeddings'
    )
    BEGIN
        CREATE TABLE ai.embeddings (
            id                  UNIQUEIDENTIFIER    NOT NULL CONSTRAINT PK_ai_embeddings PRIMARY KEY DEFAULT NEWSEQUENTIALID(),
            source_table        sysname             NOT NULL,
            source_id           VARCHAR(100)        NOT NULL,
            source_field        VARCHAR(100)        NOT NULL,
            text_content        NVARCHAR(MAX)       NOT NULL,
            embedding_model     VARCHAR(100)        NOT NULL CONSTRAINT DF_ai_embeddings_model DEFAULT 'paverbd-embedding:latest',
            embedding_vector    VARBINARY(MAX)      NULL,
            embedding_dimensions INT                NULL CONSTRAINT DF_ai_embeddings_dims DEFAULT 768,
            created_at          DATETIME2           NOT NULL CONSTRAINT DF_ai_embeddings_created DEFAULT SYSUTCDATETIME(),
            created_by          NVARCHAR(256)       NOT NULL CONSTRAINT DF_ai_embeddings_createdby DEFAULT SUSER_SNAME(),
            INDEX IX_ai_embeddings_source (source_table, source_id, source_field),
            INDEX IX_ai_embeddings_model (embedding_model)
        );
        PRINT N'  [OK] ai.embeddings CREADA';
    END
    ELSE
        PRINT N'  [~]  ai.embeddings ya existía (skip)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'PASO2 ai.embeddings: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] PASO2 ai.embeddings: ' + ERROR_MESSAGE();
END CATCH;

-- ─── PASO 3: CREATE ai.ai_warmup_models ──────────────────────────────────────
-- ADR-012: 8 modelos con prioridad 1-8 (1=más prioritario al startup)
PRINT N'';
PRINT N'── PASO 3: CREATE ai.ai_warmup_models ──────────────────────';
BEGIN TRY
    IF NOT EXISTS (
        SELECT 1 FROM INFORMATION_SCHEMA.TABLES
        WHERE TABLE_SCHEMA = 'ai' AND TABLE_NAME = 'ai_warmup_models'
    )
    BEGIN
        CREATE TABLE ai.ai_warmup_models (
            id              INT             NOT NULL IDENTITY(1,1) CONSTRAINT PK_ai_warmup_models PRIMARY KEY,
            model_name      VARCHAR(200)    NOT NULL CONSTRAINT UQ_ai_warmup_model_name UNIQUE,
            priority        INT             NOT NULL CONSTRAINT DF_ai_warmup_priority DEFAULT 5,
            warmup_prompt   NVARCHAR(MAX)   NULL,
            last_warmed_at  DATETIME2       NULL,
            is_active       BIT             NOT NULL CONSTRAINT DF_ai_warmup_active DEFAULT 1,
            created_at      DATETIME2       NOT NULL CONSTRAINT DF_ai_warmup_created DEFAULT SYSUTCDATETIME()
        );
        PRINT N'  [OK] ai.ai_warmup_models CREADA';
    END
    ELSE
        PRINT N'  [~]  ai.ai_warmup_models ya existía (skip create)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'PASO3 create ai_warmup_models: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] PASO3 create: ' + ERROR_MESSAGE();
END CATCH;

-- INSERT/MERGE 8 modelos con prioridades
BEGIN TRY
    MERGE ai.ai_warmup_models AS tgt
    USING (
        VALUES
          -- Prioridad 1: modelo experto dominio principal (más usado en planta)
          ('paverbd-experts:7b-v3.1', 1, N'Hola, confirma que estás listo para responder consultas sobre recambios industriales Páver.',      1),
          -- Prioridad 2: modelo experto legacy (fallback)
          ('paverbd-experts:7b',      2, N'Hola, confirma disponibilidad para soporte técnico Páver.',                                         1),
          -- Prioridad 3: modelo unificado grande (análisis complejos)
          ('paverbd-unified:72b',     3, N'Confirma que puedes analizar documentos técnicos y planos industriales.',                           1),
          -- Prioridad 4: visión especializada Páver
          ('paverbd-vision:11b',      4, N'Describe brevemente qué ves en una imagen de una pieza industrial.',                                1),
          -- Prioridad 5: razonamiento general
          ('qwen2.5:72b',             5, N'Summarize: industrial spare parts management in manufacturing.',                                    1),
          -- Prioridad 6: código y SQL
          ('qwen2.5-coder:7b',        6, N'Genera una consulta SQL simple: SELECT TOP 1 * FROM sys.tables;',                                   1),
          -- Prioridad 7: visión genérica
          ('llama3.2-vision:latest',  7, N'Describe what you see in a blank white image.',                                                     1),
          -- Prioridad 8: chat ligero/clasificación
          ('mistral:7b',              8, N'Responde con una sola palabra: ¿estás disponible?',                                                 1)
    ) AS src (model_name, priority, warmup_prompt, is_active)
    ON tgt.model_name = src.model_name
    WHEN MATCHED THEN UPDATE SET
        tgt.priority      = src.priority,
        tgt.warmup_prompt = src.warmup_prompt,
        tgt.is_active     = src.is_active
    WHEN NOT MATCHED BY TARGET THEN INSERT
        (model_name, priority, warmup_prompt, is_active)
    VALUES
        (src.model_name, src.priority, src.warmup_prompt, src.is_active);

    PRINT N'  [OK] ai.ai_warmup_models MERGE 8 modelos completo. Filas: ' + CAST(@@ROWCOUNT AS VARCHAR(10));
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'PASO3 MERGE warmup: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] PASO3 MERGE warmup: ' + ERROR_MESSAGE();
END CATCH;

-- ─── PASO 4: CREATE ai.index_drop_proposals ──────────────────────────────────
-- Worker O-01 HITL nocturno — propuestas índices candidatos a eliminar
PRINT N'';
PRINT N'── PASO 4: CREATE ai.index_drop_proposals ───────────────────';
BEGIN TRY
    IF NOT EXISTS (
        SELECT 1 FROM INFORMATION_SCHEMA.TABLES
        WHERE TABLE_SCHEMA = 'ai' AND TABLE_NAME = 'index_drop_proposals'
    )
    BEGIN
        -- staff PK es uniqueidentifier: FK válida
        CREATE TABLE ai.index_drop_proposals (
            id                  UNIQUEIDENTIFIER    NOT NULL CONSTRAINT PK_ai_idx_drop_proposals PRIMARY KEY DEFAULT NEWSEQUENTIALID(),
            schema_name         sysname             NOT NULL,
            table_name          sysname             NOT NULL,
            index_name          sysname             NOT NULL,
            reason              NVARCHAR(500)       NOT NULL,
            detected_at         DATETIME2           NOT NULL CONSTRAINT DF_ai_idx_drop_detected DEFAULT SYSUTCDATETIME(),
            bytes_saved         BIGINT              NULL,
            user_updates_count  BIGINT              NULL,
            approval_status     VARCHAR(20)         NOT NULL CONSTRAINT DF_ai_idx_drop_status DEFAULT 'pending'
                                CONSTRAINT CK_ai_idx_drop_status CHECK (approval_status IN ('pending','approved','rejected','applied')),
            approved_by         UNIQUEIDENTIFIER    NULL
                                CONSTRAINT FK_ai_idx_drop_approved_staff
                                    FOREIGN KEY REFERENCES box00_adn.staff(id),
            approved_at         DATETIME2           NULL,
            applied_at          DATETIME2           NULL,
            CONSTRAINT UQ_ai_idx_drop_identity UNIQUE (schema_name, table_name, index_name),
            INDEX IX_ai_idx_drops_status (approval_status)
        );
        PRINT N'  [OK] ai.index_drop_proposals CREADA';
    END
    ELSE
        PRINT N'  [~]  ai.index_drop_proposals ya existía (skip)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'PASO4 ai.index_drop_proposals: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] PASO4: ' + ERROR_MESSAGE();
END CATCH;

-- ─── PASO 5: PROC ai.sp_scan_unused_indexes ──────────────────────────────────
PRINT N'';
PRINT N'── PASO 5: CREATE/ALTER ai.sp_scan_unused_indexes ───────────';
BEGIN TRY
    -- DROP + CREATE (idempotente vía IF EXISTS)
    IF OBJECT_ID('ai.sp_scan_unused_indexes', 'P') IS NOT NULL
        DROP PROCEDURE ai.sp_scan_unused_indexes;
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'PASO5 DROP proc: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] PASO5 DROP proc: ' + ERROR_MESSAGE();
END CATCH;

BEGIN TRY
    EXEC(N'
CREATE PROCEDURE ai.sp_scan_unused_indexes
AS
BEGIN
    SET NOCOUNT ON;
    SET QUOTED_IDENTIFIER ON;

    -- Escanea sys.dm_db_index_usage_stats e inserta candidatos NUEVOS en
    -- ai.index_drop_proposals. Solo índices NONCLUSTERED sin seeks/scans/lookups
    -- pero con user_updates > 0 (peso de mantenimiento sin beneficio de lectura).
    -- MERGE para no duplicar propuestas existentes (UQ en schema+table+index).

    MERGE ai.index_drop_proposals AS tgt
    USING (
        SELECT
            s.name                              AS schema_name,
            t.name                              AS table_name,
            ix.name                             AS index_name,
            N''0 seeks/scans/lookups con '' + CAST(ISNULL(us.user_updates,0) AS NVARCHAR(20))
            + N'' writes — candidato a eliminación (O-01 AI Index Scanner)''
                                                AS reason,
            CAST(p.used_page_count * 8192 AS BIGINT)
                                                AS bytes_saved,
            ISNULL(us.user_updates, 0)          AS user_updates_count
        FROM sys.indexes ix
        JOIN sys.tables  t  ON ix.object_id = t.object_id
        JOIN sys.schemas s  ON t.schema_id  = s.schema_id
        JOIN sys.dm_db_partition_stats p
            ON p.object_id = ix.object_id AND p.index_id = ix.index_id
        LEFT JOIN sys.dm_db_index_usage_stats us
            ON us.object_id   = ix.object_id
           AND us.index_id    = ix.index_id
           AND us.database_id = DB_ID()
        WHERE
            ix.type = 2                         -- NONCLUSTERED
            AND ix.is_primary_key         = 0   -- no PK
            AND ix.is_unique_constraint   = 0   -- no UK constraint
            AND ix.is_disabled            = 0
            AND t.is_ms_shipped           = 0
            AND ISNULL(us.user_seeks,   0) = 0
            AND ISNULL(us.user_scans,   0) = 0
            AND ISNULL(us.user_lookups, 0) = 0
            AND ISNULL(us.user_updates, 0) > 0
    ) AS src ON  tgt.schema_name = src.schema_name
             AND tgt.table_name  = src.table_name
             AND tgt.index_name  = src.index_name
    WHEN NOT MATCHED BY TARGET THEN INSERT
        (schema_name, table_name, index_name, reason, bytes_saved, user_updates_count)
    VALUES
        (src.schema_name, src.table_name, src.index_name, src.reason,
         src.bytes_saved, src.user_updates_count);

    DECLARE @inserted INT = @@ROWCOUNT;
    RAISERROR(N''[sp_scan_unused_indexes] Nuevos candidatos insertados: %d'', 0, 1, @inserted) WITH NOWAIT;
END
');
    PRINT N'  [OK] ai.sp_scan_unused_indexes CREADO';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'PASO5 CREATE proc: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] PASO5 CREATE proc: ' + ERROR_MESSAGE();
END CATCH;

-- ─── PASO 6: SQL Agent Job PaverBD_AI_Index_Drop_Scanner ─────────────────────
PRINT N'';
PRINT N'── PASO 6: SQL Agent Job PaverBD_AI_Index_Drop_Scanner ──────';
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM msdb.dbo.sysjobs WHERE name = N'PaverBD_AI_Index_Drop_Scanner')
    BEGIN
        -- Crear job
        EXEC msdb.dbo.sp_add_job
            @job_name        = N'PaverBD_AI_Index_Drop_Scanner',
            @enabled         = 1,
            @description     = N'[V419 O-01] Escanea índices no usados y genera propuestas HITL en ai.index_drop_proposals. Diario 03:00.',
            @category_name   = N'Database Maintenance',
            @owner_login_name = N'sa';

        -- Paso 1 del job
        EXEC msdb.dbo.sp_add_jobstep
            @job_name       = N'PaverBD_AI_Index_Drop_Scanner',
            @step_name      = N'Scan unused indexes',
            @step_id        = 1,
            @subsystem      = N'TSQL',
            @command        = N'EXEC ai.sp_scan_unused_indexes;',
            @database_name  = N'PaverBD',
            @on_success_action = 1,  -- Quit with success
            @on_fail_action    = 2;  -- Quit with failure

        -- Horario diario 03:00
        EXEC msdb.dbo.sp_add_jobschedule
            @job_name           = N'PaverBD_AI_Index_Drop_Scanner',
            @name               = N'Daily_03h00',
            @enabled            = 1,
            @freq_type          = 4,    -- Daily
            @freq_interval      = 1,
            @active_start_time  = 30000; -- 03:00:00

        -- Asociar al servidor local
        EXEC msdb.dbo.sp_add_jobserver
            @job_name   = N'PaverBD_AI_Index_Drop_Scanner',
            @server_name = N'(LOCAL)';

        PRINT N'  [OK] Job PaverBD_AI_Index_Drop_Scanner CREADO (03:00 diario)';
    END
    ELSE
        PRINT N'  [~]  Job PaverBD_AI_Index_Drop_Scanner ya existía (skip)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'PASO6 SQL Agent Job: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] PASO6 Job: ' + ERROR_MESSAGE();
END CATCH;

-- ─── PASO 7: INVARIANTES ─────────────────────────────────────────────────────
PRINT N'';
PRINT N'── PASO 7: Invariantes ──────────────────────────────────────';

-- INV-AI-WARMUP-8
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-AI-WARMUP-8')
    BEGIN
        INSERT INTO dbo.business_invariants
            (id, code, name, description, category, enforcement_mechanism,
             verification_query, violation_severity, is_active, created_at)
        VALUES
            (NEWID(),
             'INV-AI-WARMUP-8',
             N'8 modelos IA warmup activos',
             N'La tabla ai.ai_warmup_models debe tener exactamente 8 filas con is_active=1 (ADR-012). Si faltan, el backend arranca con menos modelos precargados y latencia de primera inferencia aumenta.',
             'arquitectura',
             N'CHECK nightly + startup backend ai_warmup worker',
             N'SELECT CASE WHEN COUNT(*) = 8 THEN ''PASS'' ELSE ''FAIL: '' + CAST(COUNT(*) AS VARCHAR) + '' activos (esperado 8)'' END FROM ai.ai_warmup_models WHERE is_active = 1;',
             'high',
             1,
             SYSUTCDATETIME());
        PRINT N'  [OK] INV-AI-WARMUP-8 insertado';
    END
    ELSE
        PRINT N'  [~]  INV-AI-WARMUP-8 ya existía';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'PASO7 INV-AI-WARMUP-8: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] INV-AI-WARMUP-8: ' + ERROR_MESSAGE();
END CATCH;

-- INV-AI-EMB-EXIST
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-AI-EMB-EXIST')
    BEGIN
        INSERT INTO dbo.business_invariants
            (id, code, name, description, category, enforcement_mechanism,
             verification_query, violation_severity, is_active, created_at)
        VALUES
            (NEWID(),
             'INV-AI-EMB-EXIST',
             N'Tabla ai.embeddings existe (vector DB placeholder)',
             N'ai.embeddings debe existir como tabla de embeddings vectoriales. Es el receptor del pipeline embedding → búsqueda semántica. Si desaparece, el pipeline IA queda roto silenciosamente.',
             'arquitectura',
             N'INFORMATION_SCHEMA.TABLES CHECK',
             N'SELECT CASE WHEN EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA=''ai'' AND TABLE_NAME=''embeddings'') THEN ''PASS'' ELSE ''FAIL: ai.embeddings no existe'' END;',
             'critical',
             1,
             SYSUTCDATETIME());
        PRINT N'  [OK] INV-AI-EMB-EXIST insertado';
    END
    ELSE
        PRINT N'  [~]  INV-AI-EMB-EXIST ya existía';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'PASO7 INV-AI-EMB-EXIST: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] INV-AI-EMB-EXIST: ' + ERROR_MESSAGE();
END CATCH;

-- INV-AI-IDXDROP
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-AI-IDXDROP')
    BEGIN
        INSERT INTO dbo.business_invariants
            (id, code, name, description, category, enforcement_mechanism,
             verification_query, violation_severity, is_active, created_at)
        VALUES
            (NEWID(),
             'INV-AI-IDXDROP',
             N'Tabla ai.index_drop_proposals existe (worker O-01)',
             N'ai.index_drop_proposals debe existir. Es la cola HITL donde el worker O-01 deposita candidatos de índices a eliminar para aprobación del Director. Sin ella el job falla silencioso.',
             'operations',
             N'INFORMATION_SCHEMA.TABLES CHECK + SQL Agent job daily',
             N'SELECT CASE WHEN EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA=''ai'' AND TABLE_NAME=''index_drop_proposals'') THEN ''PASS'' ELSE ''FAIL: ai.index_drop_proposals no existe'' END;',
             'high',
             1,
             SYSUTCDATETIME());
        PRINT N'  [OK] INV-AI-IDXDROP insertado';
    END
    ELSE
        PRINT N'  [~]  INV-AI-IDXDROP ya existía';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'PASO7 INV-AI-IDXDROP: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] INV-AI-IDXDROP: ' + ERROR_MESSAGE();
END CATCH;

-- INV-AI-MODELS-8
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-AI-MODELS-8')
    BEGIN
        INSERT INTO dbo.business_invariants
            (id, code, name, description, category, enforcement_mechanism,
             verification_query, violation_severity, is_active, created_at)
        VALUES
            (NEWID(),
             'INV-AI-MODELS-8',
             N'8 modelos Ollama activos en ai.models',
             N'ai.models debe tener al menos 8 filas is_active=1 con model_family=''ollama'' (V419 sync). Refleja los modelos reales instalados en F:/PaverOS/ai/ollama/. Si baja de 8, el warmup worker no puede precarga todos los modelos.',
             'arquitectura',
             N'MERGE V419 + CHECK nightly',
             N'SELECT CASE WHEN COUNT(*) >= 8 THEN ''PASS'' ELSE ''FAIL: '' + CAST(COUNT(*) AS VARCHAR) + '' modelos ollama activos (esperado >=8)'' END FROM ai.models WHERE is_active=1 AND model_family=''ollama'';',
             'high',
             1,
             SYSUTCDATETIME());
        PRINT N'  [OK] INV-AI-MODELS-8 insertado';
    END
    ELSE
        PRINT N'  [~]  INV-AI-MODELS-8 ya existía';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'PASO7 INV-AI-MODELS-8: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] INV-AI-MODELS-8: ' + ERROR_MESSAGE();
END CATCH;

-- ─── PASO 8: migration_history INSERT idempotente ────────────────────────────
PRINT N'';
PRINT N'── PASO 8: migration_history ────────────────────────────────';
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '419')
    BEGIN
        INSERT INTO dbo.migration_history
            (version, script_name, checksum, applied_by, applied_at, success, created_at)
        VALUES
            ('419',
             'V419_ia_layer_wakeup.sql',
             'V419-ia-layer-wakeup-8models-emb-warmup-idxdrop-20260524-ok',
             SUSER_SNAME(),
             SYSUTCDATETIME(),
             1,
             SYSUTCDATETIME());
        PRINT N'  [OK] migration_history V419 insertado';
    END
    ELSE
        PRINT N'  [~]  migration_history V419 ya existía (idempotente)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'PASO8 migration_history: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] PASO8 migration_history: ' + ERROR_MESSAGE();
END CATCH;

-- ─── VERIFICACIÓN POST ───────────────────────────────────────────────────────
PRINT N'';
PRINT N'════════════════════════════════════════════════════════════';
PRINT N'VERIFICACIÓN POST V419';
PRINT N'════════════════════════════════════════════════════════════';

-- Modelos ai.models
DECLARE @models_count INT;
SELECT @models_count = COUNT(*) FROM ai.models WHERE is_active = 1 AND model_family = 'ollama';
PRINT N'ai.models ollama activos    : ' + CAST(@models_count AS VARCHAR) + N'  → ' + CASE WHEN @models_count >= 8 THEN 'PASS' ELSE 'FAIL (esperado >=8)' END;

-- ai.embeddings
DECLARE @emb_exists BIT = 0;
IF EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA='ai' AND TABLE_NAME='embeddings')
    SET @emb_exists = 1;
PRINT N'ai.embeddings existe        : ' + CASE @emb_exists WHEN 1 THEN 'PASS' ELSE 'FAIL' END;

-- ai.ai_warmup_models
DECLARE @warmup_count INT;
SELECT @warmup_count = COUNT(*) FROM ai.ai_warmup_models WHERE is_active = 1;
PRINT N'ai.ai_warmup_models activos : ' + CAST(@warmup_count AS VARCHAR) + N'  → ' + CASE WHEN @warmup_count = 8 THEN 'PASS' ELSE 'FAIL (esperado 8)' END;

-- ai.index_drop_proposals
DECLARE @idxdrop_exists BIT = 0;
IF EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA='ai' AND TABLE_NAME='index_drop_proposals')
    SET @idxdrop_exists = 1;
PRINT N'ai.index_drop_proposals     : ' + CASE @idxdrop_exists WHEN 1 THEN 'PASS' ELSE 'FAIL' END;

-- Proc
DECLARE @proc_exists BIT = 0;
IF OBJECT_ID('ai.sp_scan_unused_indexes','P') IS NOT NULL SET @proc_exists = 1;
PRINT N'ai.sp_scan_unused_indexes   : ' + CASE @proc_exists WHEN 1 THEN 'PASS' ELSE 'FAIL' END;

-- Job
DECLARE @job_exists BIT = 0;
IF EXISTS (SELECT 1 FROM msdb.dbo.sysjobs WHERE name = N'PaverBD_AI_Index_Drop_Scanner')
    SET @job_exists = 1;
PRINT N'SQL Agent job               : ' + CASE @job_exists WHEN 1 THEN 'PASS' ELSE 'FAIL (puede ser SQL Express sin Agent)' END;

-- Invariantes
DECLARE @inv_count INT;
SELECT @inv_count = COUNT(*) FROM dbo.business_invariants
WHERE code IN ('INV-AI-WARMUP-8','INV-AI-EMB-EXIST','INV-AI-IDXDROP','INV-AI-MODELS-8');
PRINT N'Invariantes AI insertados   : ' + CAST(@inv_count AS VARCHAR) + '/4  → ' + CASE WHEN @inv_count = 4 THEN 'PASS' ELSE 'FAIL' END;

-- migration_history
DECLARE @mig_ok BIT = 0;
IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='419' AND success=1)
    SET @mig_ok = 1;
PRINT N'migration_history V419      : ' + CASE @mig_ok WHEN 1 THEN 'PASS' ELSE 'FAIL' END;

-- ── VERDICT FINAL ──
PRINT N'';
PRINT N'Errores acumulados: ' + CAST(@errcount AS VARCHAR);
IF LEN(@log) > 0
BEGIN
    PRINT N'Log errores:';
    PRINT @log;
END

DECLARE @duration_ms INT = DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME());

-- Calcular verdict
DECLARE @verdict_ok BIT = 1;
IF @models_count  < 8   SET @verdict_ok = 0;
IF @emb_exists    = 0   SET @verdict_ok = 0;
IF @warmup_count  <> 8  SET @verdict_ok = 0;
IF @idxdrop_exists= 0   SET @verdict_ok = 0;
IF @proc_exists   = 0   SET @verdict_ok = 0;
IF @inv_count     < 4   SET @verdict_ok = 0;
IF @mig_ok        = 0   SET @verdict_ok = 0;
IF @errcount      > 0   SET @verdict_ok = 0;

PRINT N'';
PRINT N'════════════════════════════════════════════════════════════';
PRINT N'V419 VERDICT: ' + CASE @verdict_ok WHEN 1 THEN 'PASS ✓ (' + CAST(@duration_ms AS VARCHAR) + 'ms)' ELSE 'FAIL ✗ (' + CAST(@errcount AS VARCHAR) + ' errores)' END;
PRINT N'════════════════════════════════════════════════════════════';
