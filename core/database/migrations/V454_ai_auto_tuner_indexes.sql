-- =============================================================================
-- V454 — AI Auto-Tuner: Missing Index Proposals (HITL)
-- Propone índices nuevos basado en sys.dm_db_missing_index_details + scoring
-- =============================================================================
-- Autor   : SONNET-V454 (Claude claude-sonnet-4-6) + Concilio PaverOS
-- Fecha   : 2026-05-24
-- Biblia  : ADR-008 BD Perfecta, ADR-010 Observabilidad IA, ADR-015 Frontend Adaptive
-- Patrón  : V419 (ai.index_drop_proposals), V443 (anomaly detector)
-- Objetos :
--   ai.index_create_proposals         (tabla cola HITL propuestas nuevos índices)
--   ai.sp_scan_missing_indexes         (proc DMV → proposals, MERGE idempotente)
--   ai.sp_apply_index_proposal         (proc HITL aplica DDL cuando approved)
--   ai.v_index_create_pending          (vista top-20 pending por score DESC)
--   Job SQL Agent: PaverBD_AI_Missing_Index_Scanner (diario 02:30)
--   INV-IDX-PROP-OK                    en dbo.business_invariants
-- Backfill: ejecuta ai.sp_scan_missing_indexes al final para poblar desde DMVs
-- Idempotente : SÍ — re-ejecutable sin errores
-- =============================================================================

SET NOCOUNT ON;
SET XACT_ABORT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET ARITHABORT ON;
GO

USE PaverBD;
GO

PRINT N'════════════════════════════════════════════════════════════════';
PRINT N'V454 START — AI Auto-Tuner Missing Index Proposals';
PRINT CONVERT(NVARCHAR(30), SYSUTCDATETIME(), 126);
PRINT N'════════════════════════════════════════════════════════════════';
GO

-- =============================================================================
-- BLOQUE 1: Tabla ai.index_create_proposals
-- Cola HITL de propuestas de nuevos índices (espejo de ai.index_drop_proposals)
-- =============================================================================
PRINT N'';
PRINT N'[V454] BLOQUE 1 — Tabla ai.index_create_proposals...';
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.tables t
    JOIN sys.schemas s ON t.schema_id = s.schema_id
    WHERE s.name = 'ai' AND t.name = 'index_create_proposals'
)
BEGIN
    CREATE TABLE ai.index_create_proposals (
        -- PK
        id                          UNIQUEIDENTIFIER    NOT NULL
            CONSTRAINT PK_ai_idx_create_proposals PRIMARY KEY
            CONSTRAINT DF_ai_idx_create_id DEFAULT NEWSEQUENTIALID(),

        -- Localización del índice propuesto
        schema_name                 SYSNAME             NOT NULL,
        table_name                  SYSNAME             NOT NULL,

        -- Columnas del índice
        proposed_columns            NVARCHAR(500)       NOT NULL,   -- key columns
        proposed_included_columns   NVARCHAR(1000)      NULL,       -- INCLUDE (nullable si no hay)

        -- Scoring DMV: avg_total_user_cost * avg_user_impact * (seeks + scans)
        improvement_score           DECIMAL(15,4)       NOT NULL
            CONSTRAINT CK_ai_idx_create_score CHECK (improvement_score >= 0),

        -- Estimación porcentual de mejora (avg_user_impact del DMV)
        estimated_impact_pct        DECIMAL(5,2)        NOT NULL
            CONSTRAINT CK_ai_idx_create_impact CHECK (estimated_impact_pct BETWEEN 0 AND 100),

        -- Razón legible generada automáticamente
        reason                      NVARCHAR(500)       NOT NULL,

        -- Timestamp detección
        detected_at                 DATETIME2           NOT NULL
            CONSTRAINT DF_ai_idx_create_detected DEFAULT SYSUTCDATETIME(),

        -- Ciclo de vida HITL: pending → approved/rejected → applied/expired
        approval_status             VARCHAR(20)         NOT NULL
            CONSTRAINT DF_ai_idx_create_status DEFAULT 'pending'
            CONSTRAINT CK_ai_idx_create_status CHECK (
                approval_status IN ('pending','approved','rejected','applied','expired')
            ),

        -- Aprobación humana (Director)
        approved_by                 UNIQUEIDENTIFIER    NULL
            CONSTRAINT FK_ai_idx_create_approved_staff
                FOREIGN KEY REFERENCES box00_adn.staff(id),
        approved_at                 DATETIME2           NULL,

        -- Aplicación
        applied_at                  DATETIME2           NULL,
        applied_index_name          SYSNAME             NULL,
        applied_ddl                 NVARCHAR(MAX)       NULL,

        -- Futuro: scoring paverbd-experts:perf
        llm_review                  NVARCHAR(2000)      NULL,

        -- Multitenancy
        company_id                  UNIQUEIDENTIFIER    NULL,

        -- Idempotencia: no duplicar misma propuesta schema+table+columns
        CONSTRAINT UQ_ai_idx_create_identity
            UNIQUE (schema_name, table_name, proposed_columns)

    ) ON [FG_AI];

    -- Índice de trabajo: status + score para vista y HITL queries
    CREATE INDEX IX_ai_idx_create_status_score
        ON ai.index_create_proposals (approval_status, improvement_score DESC)
        ON [FG_AI];

    -- Índice auxiliar: detección temporal (expiración, monitoreo)
    CREATE INDEX IX_ai_idx_create_detected
        ON ai.index_create_proposals (detected_at DESC)
        ON [FG_AI];

    PRINT N'[V454] Tabla ai.index_create_proposals CREADA OK.';
END
ELSE
BEGIN
    PRINT N'[V454] Tabla ai.index_create_proposals ya existe — skip creación.';
END
GO

-- =============================================================================
-- BLOQUE 2: Proc ai.sp_scan_missing_indexes
-- Lee DMVs, calcula score, INSERT idempotente (MERGE por UQ)
-- Filtra: solo schemas de usuario, score > 1000
-- =============================================================================
PRINT N'';
PRINT N'[V454] BLOQUE 2 — Proc ai.sp_scan_missing_indexes...';
GO

IF OBJECT_ID('ai.sp_scan_missing_indexes', 'P') IS NOT NULL
    DROP PROCEDURE ai.sp_scan_missing_indexes;
GO

CREATE PROCEDURE ai.sp_scan_missing_indexes
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET QUOTED_IDENTIFIER ON;
    SET ANSI_NULLS ON;
    SET ANSI_WARNINGS ON;
    SET ARITHABORT ON;

    -- -------------------------------------------------------------------------
    -- 1. Materializar candidatos desde DMVs en tabla temporal
    --    Filtra schemas de usuario + score > 1000
    --    Agrega equality + inequality en proposed_columns (convención SQL Server)
    -- -------------------------------------------------------------------------
    DECLARE @scan_at DATETIME2 = SYSUTCDATETIME();

    -- Tabla temporal para resultado DMV (DMVs no permiten acceso directo en MERGE
    -- porque sys.dm_db_missing_index_details no es estable durante un MERGE)
    CREATE TABLE #candidates (
        schema_name                 SYSNAME         NOT NULL,
        table_name                  SYSNAME         NOT NULL,
        proposed_columns            NVARCHAR(500)   NOT NULL,
        proposed_included_columns   NVARCHAR(1000)  NULL,
        improvement_score           DECIMAL(15,4)   NOT NULL,
        estimated_impact_pct        DECIMAL(5,2)    NOT NULL,
        reason                      NVARCHAR(500)   NOT NULL
    );

    -- Deduplicar por (schema, table, proposed_columns): varios grupos DMV pueden
    -- recomendar el mismo conjunto de columnas con distintos included_columns;
    -- nos quedamos con el de mayor improvement_score usando ROW_NUMBER.
    INSERT INTO #candidates
        (schema_name, table_name, proposed_columns, proposed_included_columns,
         improvement_score, estimated_impact_pct, reason)
    SELECT
        schema_name,
        table_name,
        proposed_columns,
        proposed_included_columns,
        improvement_score,
        estimated_impact_pct,
        reason
    FROM (
        SELECT
            s.name                                                          AS schema_name,
            t.name                                                          AS table_name,
            -- proposed_columns: equality primero, luego inequality (práctica SQL Server)
            CASE
                WHEN d.equality_columns IS NOT NULL AND d.inequality_columns IS NOT NULL
                    THEN d.equality_columns + N', ' + d.inequality_columns
                WHEN d.equality_columns IS NOT NULL
                    THEN d.equality_columns
                ELSE d.inequality_columns
            END                                                             AS proposed_columns,
            d.included_columns                                              AS proposed_included_columns,
            CAST(
                gs.avg_total_user_cost
                * gs.avg_user_impact
                * (gs.user_seeks + gs.user_scans)
            AS DECIMAL(15,4))                                               AS improvement_score,
            CAST(gs.avg_user_impact AS DECIMAL(5,2))                        AS estimated_impact_pct,
            CAST(
                N'DMV: seeks=' + CAST(gs.user_seeks AS NVARCHAR(20))
                + N' scans=' + CAST(gs.user_scans AS NVARCHAR(20))
                + N' cost=' + CAST(CAST(gs.avg_total_user_cost AS DECIMAL(10,2)) AS NVARCHAR(20))
                + N' impact=' + CAST(CAST(gs.avg_user_impact AS DECIMAL(5,1)) AS NVARCHAR(10))
                + N'%'
            AS NVARCHAR(500))                                               AS reason,
            -- Dedup: por (schema, table, proposed_columns) → el de mayor score
            ROW_NUMBER() OVER (
                PARTITION BY
                    s.name,
                    t.name,
                    CASE
                        WHEN d.equality_columns IS NOT NULL AND d.inequality_columns IS NOT NULL
                            THEN d.equality_columns + N', ' + d.inequality_columns
                        WHEN d.equality_columns IS NOT NULL
                            THEN d.equality_columns
                        ELSE d.inequality_columns
                    END
                ORDER BY
                    gs.avg_total_user_cost * gs.avg_user_impact * (gs.user_seeks + gs.user_scans) DESC
            ) AS rn
        FROM sys.dm_db_missing_index_details  d
        JOIN sys.dm_db_missing_index_groups   g  ON d.index_handle       = g.index_handle
        JOIN sys.dm_db_missing_index_group_stats gs ON g.index_group_handle = gs.group_handle
        JOIN sys.objects o                        ON d.object_id          = o.object_id
        JOIN sys.schemas s                        ON o.schema_id          = s.schema_id
        JOIN sys.tables  t                        ON o.object_id          = t.object_id
        WHERE
            -- Excluir schemas de sistema
            s.name NOT IN ('sys', 'INFORMATION_SCHEMA')
            -- Excluir objetos de sistema internos
            AND o.is_ms_shipped = 0
            -- Umbral mínimo de relevancia
            AND CAST(
                gs.avg_total_user_cost
                * gs.avg_user_impact
                * (gs.user_seeks + gs.user_scans)
            AS DECIMAL(15,4)) > 1000
            -- Solo cuando hay columnas de índice definidas
            AND (d.equality_columns IS NOT NULL OR d.inequality_columns IS NOT NULL)
    ) AS raw
    WHERE rn = 1;

    DECLARE @candidates_count INT = @@ROWCOUNT;

    -- -------------------------------------------------------------------------
    -- 2. MERGE idempotente hacia ai.index_create_proposals
    --    UQ en (schema_name, table_name, proposed_columns) evita duplicados
    --    UPDATE si score cambió (DMVs acumulan con el tiempo)
    -- -------------------------------------------------------------------------
    MERGE ai.index_create_proposals AS tgt
    USING #candidates AS src
    ON  tgt.schema_name       = src.schema_name
    AND tgt.table_name        = src.table_name
    AND tgt.proposed_columns  = src.proposed_columns
    -- WHEN MATCHED: actualizar score si mejoró (propuesta ya conocida)
    WHEN MATCHED AND tgt.approval_status = 'pending' AND src.improvement_score > tgt.improvement_score
    THEN UPDATE SET
        tgt.improvement_score           = src.improvement_score,
        tgt.estimated_impact_pct        = src.estimated_impact_pct,
        tgt.proposed_included_columns   = src.proposed_included_columns,
        tgt.reason                      = src.reason,
        tgt.detected_at                 = @scan_at
    -- WHEN NOT MATCHED: nueva propuesta → status pending para HITL Director
    WHEN NOT MATCHED BY TARGET THEN INSERT
        (schema_name, table_name, proposed_columns, proposed_included_columns,
         improvement_score, estimated_impact_pct, reason, detected_at, approval_status)
    VALUES
        (src.schema_name, src.table_name, src.proposed_columns, src.proposed_included_columns,
         src.improvement_score, src.estimated_impact_pct, src.reason, @scan_at, 'pending');

    DECLARE @merged INT = @@ROWCOUNT;

    DROP TABLE #candidates;

    -- -------------------------------------------------------------------------
    -- 3. Expirar propuestas pending de más de 90 días sin actividad
    --    (los DMVs se resetean tras restart — si ya no aparecen, probablemente
    --     ya no son relevantes)
    -- -------------------------------------------------------------------------
    UPDATE ai.index_create_proposals
    SET    approval_status = 'expired'
    WHERE  approval_status = 'pending'
      AND  detected_at < DATEADD(DAY, -90, SYSUTCDATETIME());

    DECLARE @expired INT = @@ROWCOUNT;

    -- -------------------------------------------------------------------------
    -- 4. Resumen para el job y para el registro
    -- -------------------------------------------------------------------------
    DECLARE @pending_total INT;
    SELECT @pending_total = COUNT(*) FROM ai.index_create_proposals WHERE approval_status = 'pending';

    RAISERROR(
        N'[sp_scan_missing_indexes] Candidatos DMV: %d | MERGE afectados: %d | Expirados: %d | Pending total: %d',
        0, 1,
        @candidates_count, @merged, @expired, @pending_total
    ) WITH NOWAIT;

    -- Retornar resumen para consumo externo (job, backend, tests)
    SELECT
        @candidates_count   AS candidates_from_dmv,
        @merged             AS merge_affected,
        @expired            AS proposals_expired,
        @pending_total      AS total_pending,
        @scan_at            AS scanned_at;
END;
GO

PRINT N'[V454] Proc ai.sp_scan_missing_indexes CREADO OK.';
GO

-- =============================================================================
-- BLOQUE 3: Proc ai.sp_apply_index_proposal(@proposal_id, @approved_by)
-- HITL: solo ejecuta si approval_status='approved'
-- Genera DDL, ejecuta ONLINE, registra en audit_ledger
-- =============================================================================
PRINT N'';
PRINT N'[V454] BLOQUE 3 — Proc ai.sp_apply_index_proposal...';
GO

IF OBJECT_ID('ai.sp_apply_index_proposal', 'P') IS NOT NULL
    DROP PROCEDURE ai.sp_apply_index_proposal;
GO

CREATE PROCEDURE ai.sp_apply_index_proposal
    @proposal_id    UNIQUEIDENTIFIER,
    @approved_by    UNIQUEIDENTIFIER    -- staff.id del Director que aprueba
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET QUOTED_IDENTIFIER ON;
    SET ANSI_NULLS ON;
    SET ANSI_WARNINGS ON;
    SET ARITHABORT ON;

    -- -------------------------------------------------------------------------
    -- 1. Cargar propuesta y validar estado
    -- -------------------------------------------------------------------------
    DECLARE
        @schema_name                SYSNAME,
        @table_name                 SYSNAME,
        @proposed_columns           NVARCHAR(500),
        @proposed_included_columns  NVARCHAR(1000),
        @current_status             VARCHAR(20),
        @improvement_score          DECIMAL(15,4);

    SELECT
        @schema_name                = schema_name,
        @table_name                 = table_name,
        @proposed_columns           = proposed_columns,
        @proposed_included_columns  = proposed_included_columns,
        @current_status             = approval_status,
        @improvement_score          = improvement_score
    FROM ai.index_create_proposals
    WHERE id = @proposal_id;

    -- Propuesta no encontrada
    IF @schema_name IS NULL
    BEGIN
        DECLARE @pid_str NVARCHAR(50) = CAST(@proposal_id AS NVARCHAR(50));
        RAISERROR(N'[sp_apply_index_proposal] Propuesta %s no encontrada.', 16, 1, @pid_str);
        RETURN;
    END

    -- Solo se aplica si está en estado 'approved'
    IF @current_status <> 'approved'
    BEGIN
        RAISERROR(
            N'[sp_apply_index_proposal] Estado actual: %s. Solo se aplica si approval_status=''approved''.',
            16, 1, @current_status
        );
        RETURN;
    END

    -- -------------------------------------------------------------------------
    -- 2. Verificar que el aprobador existe en box00_adn.staff
    -- -------------------------------------------------------------------------
    IF NOT EXISTS (SELECT 1 FROM box00_adn.staff WHERE id = @approved_by)
    BEGIN
        DECLARE @ab_str NVARCHAR(50) = CAST(@approved_by AS NVARCHAR(50));
        RAISERROR(N'[sp_apply_index_proposal] @approved_by %s no existe en box00_adn.staff.', 16, 1, @ab_str);
        RETURN;
    END

    -- -------------------------------------------------------------------------
    -- 3. Generar nombre del índice
    --    Formato: IX_ai_proposed_<schema>_<table>_<8hex del proposal_id>
    --    sysname = nvarchar(128): safe máximo
    -- -------------------------------------------------------------------------
    DECLARE @index_suffix  NVARCHAR(20) = UPPER(LEFT(REPLACE(CAST(@proposal_id AS NVARCHAR(36)),'-',''), 8));
    DECLARE @index_name    SYSNAME      = N'IX_ai_prop_' + @schema_name + N'_' + @table_name + N'_' + @index_suffix;

    -- Truncar si excede 128 chars (sysname limit)
    IF LEN(@index_name) > 128
        SET @index_name = LEFT(@index_name, 128);

    -- -------------------------------------------------------------------------
    -- 4. Construir DDL
    --    WITH (ONLINE = ON) para no bloquear producción
    --    ON [FG_AI] para alineamiento con arquitectura filegroups PaverOS
    -- -------------------------------------------------------------------------
    DECLARE @ddl NVARCHAR(MAX);

    SET @ddl = N'CREATE INDEX ' + QUOTENAME(@index_name)
             + N' ON ' + QUOTENAME(@schema_name) + N'.' + QUOTENAME(@table_name)
             + N' (' + @proposed_columns + N')'
             + CASE
                   WHEN @proposed_included_columns IS NOT NULL AND LEN(LTRIM(@proposed_included_columns)) > 0
                   THEN N' INCLUDE (' + @proposed_included_columns + N')'
                   ELSE N''
               END
             + N' WITH (ONLINE = ON, SORT_IN_TEMPDB = ON, FILLFACTOR = 90)'
             + N' ON [FG_AI]';

    -- -------------------------------------------------------------------------
    -- 5. Ejecutar DDL dinámico
    -- -------------------------------------------------------------------------
    BEGIN TRY
        EXEC sp_executesql @ddl;
    END TRY
    BEGIN CATCH
        DECLARE @err_msg NVARCHAR(2048) = ERROR_MESSAGE();
        RAISERROR(
            N'[sp_apply_index_proposal] Error ejecutando DDL: %s | DDL: %s',
            16, 1, @err_msg, @ddl
        );
        RETURN;
    END CATCH;

    -- -------------------------------------------------------------------------
    -- 6. Actualizar propuesta como aplicada
    -- -------------------------------------------------------------------------
    UPDATE ai.index_create_proposals
    SET
        approval_status     = 'applied',
        approved_by         = @approved_by,
        approved_at         = ISNULL(approved_at, SYSUTCDATETIME()),  -- puede ya tener fecha
        applied_at          = SYSUTCDATETIME(),
        applied_index_name  = @index_name,
        applied_ddl         = @ddl
    WHERE id = @proposal_id;

    -- -------------------------------------------------------------------------
    -- 7. Registrar en audit_ledger (trazabilidad IATF / gobernanza)
    -- -------------------------------------------------------------------------
    BEGIN TRY
        INSERT INTO dbo.audit_ledger
            (table_name, schema_name, operation, user_name, operation_date,
             old_values, new_values, company_id)
        SELECT
            'index_create_proposals',
            'ai',
            'INDEX_APPLIED',
            SYSTEM_USER,
            SYSUTCDATETIME(),
            NULL,
            (SELECT
                p.id,
                p.schema_name,
                p.table_name,
                p.applied_index_name,
                p.improvement_score,
                p.applied_at
             FROM ai.index_create_proposals p WHERE p.id = @proposal_id
             FOR JSON PATH, WITHOUT_ARRAY_WRAPPER),
            (SELECT TOP 1 company_id FROM ai.index_create_proposals WHERE id = @proposal_id);
    END TRY
    BEGIN CATCH
        -- No abortar si audit falla — el índice ya se creó correctamente
        PRINT N'[sp_apply_index_proposal] ADVERTENCIA: audit_ledger insert falló: ' + ERROR_MESSAGE();
    END CATCH;

    -- -------------------------------------------------------------------------
    -- 8. Resumen éxito
    -- -------------------------------------------------------------------------
    DECLARE @score_str  NVARCHAR(30)  = CAST(@improvement_score AS NVARCHAR(30));
    DECLARE @prop_str   NVARCHAR(50)  = CAST(@proposal_id       AS NVARCHAR(50));
    RAISERROR(
        N'[sp_apply_index_proposal] EXITO — Indice creado: %s | Score: %s | Propuesta: %s',
        0, 1,
        @index_name,
        @score_str,
        @prop_str
    ) WITH NOWAIT;

    SELECT
        @proposal_id        AS proposal_id,
        @index_name         AS created_index_name,
        @ddl                AS applied_ddl,
        @improvement_score  AS improvement_score,
        SYSUTCDATETIME()    AS applied_at;
END;
GO

PRINT N'[V454] Proc ai.sp_apply_index_proposal CREADO OK.';
GO

-- =============================================================================
-- BLOQUE 4: Vista ai.v_index_create_pending WITH SCHEMABINDING
-- Top 20 propuestas pending ordenadas por improvement_score DESC
-- WITH SCHEMABINDING — garantiza que las columnas referenciadas no cambian sin
-- actualizar la vista (contrato arquitectónico)
-- =============================================================================
PRINT N'';
PRINT N'[V454] BLOQUE 4 — Vista ai.v_index_create_pending...';
GO

IF OBJECT_ID('ai.v_index_create_pending', 'V') IS NOT NULL
    DROP VIEW ai.v_index_create_pending;
GO

-- Nota: WITH SCHEMABINDING requiere nombres de 2 partes en todas las referencias
-- y no permite SELECT *. Usamos la tabla ai.index_create_proposals directamente.
-- TOP en vistas WITH SCHEMABINDING requiere ORDER BY con TOP — usamos TOP 20.
CREATE VIEW ai.v_index_create_pending
WITH SCHEMABINDING
AS
    SELECT TOP 20
        p.id,
        p.schema_name,
        p.table_name,
        p.proposed_columns,
        p.proposed_included_columns,
        p.improvement_score,
        p.estimated_impact_pct,
        p.reason,
        p.detected_at,
        p.approval_status,
        p.llm_review
    FROM ai.index_create_proposals AS p
    WHERE p.approval_status = 'pending'
    ORDER BY p.improvement_score DESC;
GO

PRINT N'[V454] Vista ai.v_index_create_pending CREADA OK.';
GO

-- =============================================================================
-- BLOQUE 5: SQL Agent Job — PaverBD_AI_Missing_Index_Scanner
-- Diario 02:30 (antes del drop-index scanner a las 03:00)
-- =============================================================================
PRINT N'';
PRINT N'[V454] BLOQUE 5 — SQL Agent Job PaverBD_AI_Missing_Index_Scanner...';
GO

-- Eliminar job anterior si existe (idempotente — recrear con config correcta)
IF EXISTS (SELECT 1 FROM msdb.dbo.sysjobs WHERE name = N'PaverBD_AI_Missing_Index_Scanner')
BEGIN
    EXEC msdb.dbo.sp_delete_job
        @job_name = N'PaverBD_AI_Missing_Index_Scanner',
        @delete_unused_schedule = 1;
    PRINT N'[V454] Job anterior eliminado para recrear (idempotente).';
END
GO

BEGIN TRANSACTION;
BEGIN TRY
    -- Crear job
    EXEC msdb.dbo.sp_add_job
        @job_name           = N'PaverBD_AI_Missing_Index_Scanner',
        @enabled            = 1,
        @description        = N'V454 — Escanea sys.dm_db_missing_index_details y propone índices con score>1000 en ai.index_create_proposals (HITL Director). Diario 02:30, 30min antes del drop-scanner.',
        @category_name      = N'Database Maintenance',
        @owner_login_name   = N'sa',
        @notify_level_eventlog = 2;  -- log on failure

    -- Step único
    EXEC msdb.dbo.sp_add_jobstep
        @job_name           = N'PaverBD_AI_Missing_Index_Scanner',
        @step_name          = N'Scan missing indexes DMV → proposals',
        @step_id            = 1,
        @subsystem          = N'TSQL',
        @command            = N'
SET NOCOUNT ON;
SET XACT_ABORT ON;
EXEC ai.sp_scan_missing_indexes;
',
        @database_name      = N'PaverBD',
        @on_success_action  = 1,   -- quit with success
        @on_fail_action     = 2,   -- quit with failure
        @retry_attempts     = 1,
        @retry_interval     = 5;

    -- Schedule: diario 02:30:00
    EXEC msdb.dbo.sp_add_schedule
        @schedule_name          = N'PaverBD_AI_Missing_Index_Scanner_Daily_0230',
        @freq_type              = 4,        -- Daily
        @freq_interval          = 1,
        @freq_subday_type       = 1,        -- once per day
        @freq_subday_interval   = 0,
        @active_start_time      = 23000;    -- 02:30:00 → HHMMSS = 023000

    EXEC msdb.dbo.sp_attach_schedule
        @job_name       = N'PaverBD_AI_Missing_Index_Scanner',
        @schedule_name  = N'PaverBD_AI_Missing_Index_Scanner_Daily_0230';

    EXEC msdb.dbo.sp_add_jobserver
        @job_name    = N'PaverBD_AI_Missing_Index_Scanner',
        @server_name = N'(LOCAL)';

    COMMIT TRANSACTION;
    PRINT N'[V454] Job PaverBD_AI_Missing_Index_Scanner CREADO OK (02:30 diario).';
END TRY
BEGIN CATCH
    ROLLBACK TRANSACTION;
    -- No abortar migración por fallo de Agent (puede ser SQL Express)
    PRINT N'[V454] ADVERTENCIA Job Agent: ' + ERROR_MESSAGE();
    PRINT N'[V454] En SQL Express sin Agent, ejecutar manualmente: EXEC ai.sp_scan_missing_indexes;';
END CATCH;
GO

-- =============================================================================
-- BLOQUE 6: Backfill inicial — poblar proposals desde DMVs actuales
-- =============================================================================
PRINT N'';
PRINT N'[V454] BLOQUE 6 — Backfill inicial ai.sp_scan_missing_indexes...';
GO

EXEC ai.sp_scan_missing_indexes;
GO

PRINT N'[V454] Backfill completado.';
GO

-- =============================================================================
-- BLOQUE 7: Invariante INV-IDX-PROP-OK
-- Anomaly: propuestas pending >30d sin acción = workflow roto o Director no revisa
-- =============================================================================
PRINT N'';
PRINT N'[V454] BLOQUE 7 — Invariante INV-IDX-PROP-OK...';
GO

IF NOT EXISTS (
    SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-IDX-PROP-OK'
)
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-IDX-PROP-OK',
        N'Propuestas missing-index sin revisar ≤30d',
        N'Ninguna propuesta de índice nuevo (ai.index_create_proposals) puede permanecer '
        + N'en estado pending más de 30 días. Transcurrido ese plazo sin aprobación/rechazo '
        + N'del Director, el workflow HITL está roto. Las propuestas se marcan ''expired'' '
        + N'automáticamente por ai.sp_scan_missing_indexes, pero el invariante detecta '
        + N'si ese mecanismo también falla.',
        'operations',
        'ADR-008/ADR-010',
        N'ADR-008 BD Perfecta § Performance / ADR-010 IA-Observabilidad',
        N'SQL Agent Job PaverBD_AI_Missing_Index_Scanner (02:30) + revisión HITL Director',
        N'SELECT CASE WHEN COUNT(*) = 0 THEN ''PASS'' '
        + N'ELSE ''FAIL: '' + CAST(COUNT(*) AS NVARCHAR(10)) + '' proposals pending >30d'' END '
        + N'FROM ai.index_create_proposals '
        + N'WHERE approval_status = ''pending'' '
        + N'AND detected_at < DATEADD(DAY, -30, SYSUTCDATETIME())',
        'high',
        1,
        SYSUTCDATETIME()
    );
    PRINT N'[V454] Invariante INV-IDX-PROP-OK INSERTADO.';
END
ELSE
BEGIN
    PRINT N'[V454] Invariante INV-IDX-PROP-OK ya existe — skip.';
END
GO

-- =============================================================================
-- BLOQUE 8: migration_history INSERT idempotente
-- =============================================================================
PRINT N'';
PRINT N'[V454] BLOQUE 8 — migration_history...';
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '454')
BEGIN
    INSERT INTO dbo.migration_history
        (version, script_name, checksum, applied_by, applied_at, success, created_at)
    VALUES (
        '454',
        'V454_ai_auto_tuner_indexes.sql',
        CONVERT(VARCHAR(64),
            HASHBYTES('SHA2_256', N'V454_ai_auto_tuner_missing_index_proposals_hitl'),
            2),
        SYSTEM_USER,
        SYSUTCDATETIME(),
        1,
        SYSUTCDATETIME()
    );
    PRINT N'[V454] migration_history version=454 INSERTADO.';
END
ELSE
BEGIN
    PRINT N'[V454] migration_history v=454 ya existe — skip.';
END
GO

-- =============================================================================
-- BLOQUE 9: POST-FLIGHT — 8 capas de verificación
-- =============================================================================
PRINT N'';
PRINT N'════════════════════════════════════════════════════════════════';
PRINT N'[V454] POST-FLIGHT — 8 capas';
PRINT N'════════════════════════════════════════════════════════════════';
GO

-- CAPA 1: Existencia de objetos estructurales
DECLARE @tbl_exists   BIT = 0;
DECLARE @vw_exists    BIT = 0;
DECLARE @sp_scan_ok   BIT = 0;
DECLARE @sp_apply_ok  BIT = 0;
DECLARE @job_ok       BIT = 0;
DECLARE @inv_ok       BIT = 0;
DECLARE @mig_ok       BIT = 0;
DECLARE @proposals_n  INT = 0;
DECLARE @errcount     INT = 0;

IF EXISTS (SELECT 1 FROM sys.tables t JOIN sys.schemas s ON t.schema_id=s.schema_id WHERE s.name='ai' AND t.name='index_create_proposals')   SET @tbl_exists  = 1;
IF OBJECT_ID('ai.v_index_create_pending',  'V') IS NOT NULL   SET @vw_exists   = 1;
IF OBJECT_ID('ai.sp_scan_missing_indexes', 'P') IS NOT NULL   SET @sp_scan_ok  = 1;
IF OBJECT_ID('ai.sp_apply_index_proposal', 'P') IS NOT NULL   SET @sp_apply_ok = 1;
IF EXISTS (SELECT 1 FROM msdb.dbo.sysjobs WHERE name=N'PaverBD_AI_Missing_Index_Scanner') SET @job_ok = 1;
IF EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-IDX-PROP-OK' AND is_active=1) SET @inv_ok = 1;
IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='454' AND success=1) SET @mig_ok = 1;

SELECT @proposals_n = COUNT(*) FROM ai.index_create_proposals;

PRINT N'CAPA 1 — Objetos estructurales:';
PRINT N'  ai.index_create_proposals TABLE : ' + CASE @tbl_exists  WHEN 1 THEN 'PASS' ELSE 'FAIL' END;
PRINT N'  ai.v_index_create_pending VIEW  : ' + CASE @vw_exists   WHEN 1 THEN 'PASS' ELSE 'FAIL' END;
PRINT N'  ai.sp_scan_missing_indexes PROC : ' + CASE @sp_scan_ok  WHEN 1 THEN 'PASS' ELSE 'FAIL' END;
PRINT N'  ai.sp_apply_index_proposal PROC : ' + CASE @sp_apply_ok WHEN 1 THEN 'PASS' ELSE 'FAIL' END;
IF @tbl_exists=0 OR @vw_exists=0 OR @sp_scan_ok=0 OR @sp_apply_ok=0 SET @errcount += 1;

PRINT N'';
PRINT N'CAPA 2 — Job SQL Agent:';
PRINT N'  PaverBD_AI_Missing_Index_Scanner: ' + CASE @job_ok WHEN 1 THEN 'PASS' ELSE 'WARN (puede ser SQL Express)' END;

PRINT N'';
PRINT N'CAPA 3 — Invariante:';
PRINT N'  INV-IDX-PROP-OK active          : ' + CASE @inv_ok WHEN 1 THEN 'PASS' ELSE 'FAIL' END;
IF @inv_ok=0 SET @errcount += 1;

PRINT N'';
PRINT N'CAPA 4 — migration_history:';
PRINT N'  version=454 success=1           : ' + CASE @mig_ok WHEN 1 THEN 'PASS' ELSE 'FAIL' END;
IF @mig_ok=0 SET @errcount += 1;

PRINT N'';
PRINT N'CAPA 5 — Backfill proposals:';
PRINT N'  Total proposals insertados      : ' + CAST(@proposals_n AS NVARCHAR(10));
-- No es FAIL si 0 (puede que los DMVs estén vacíos en una instancia fresca)
GO

-- CAPA 6: Contenido de proposals (top 5 por score)
PRINT N'';
PRINT N'CAPA 6 — Top proposals por improvement_score:';
GO

SELECT TOP 5
    schema_name,
    table_name,
    LEFT(proposed_columns, 60)          AS proposed_columns_trunc,
    improvement_score,
    estimated_impact_pct,
    approval_status
FROM ai.index_create_proposals
ORDER BY improvement_score DESC;
GO

-- CAPA 7: Vista ai.v_index_create_pending funciona
PRINT N'';
PRINT N'CAPA 7 — Vista ai.v_index_create_pending (top 3):';
GO

SELECT TOP 3
    schema_name,
    table_name,
    improvement_score,
    estimated_impact_pct,
    approval_status
FROM ai.v_index_create_pending;
GO

-- CAPA 8: Constraints y UQ correctos
PRINT N'';
PRINT N'CAPA 8 — Constraints de ai.index_create_proposals:';
GO

SELECT
    tc.CONSTRAINT_NAME,
    tc.CONSTRAINT_TYPE,
    kc.COLUMN_NAME
FROM INFORMATION_SCHEMA.TABLE_CONSTRAINTS tc
JOIN INFORMATION_SCHEMA.KEY_COLUMN_USAGE kc
    ON tc.CONSTRAINT_NAME = kc.CONSTRAINT_NAME
    AND tc.TABLE_NAME = kc.TABLE_NAME
WHERE tc.TABLE_SCHEMA = 'ai'
  AND tc.TABLE_NAME   = 'index_create_proposals'
ORDER BY tc.CONSTRAINT_TYPE, kc.ORDINAL_POSITION;
GO

-- VERDICT FINAL
PRINT N'';
PRINT N'════════════════════════════════════════════════════════════════';
DECLARE @v_tbl   BIT = 0; DECLARE @v_vw  BIT = 0; DECLARE @v_sp1 BIT = 0;
DECLARE @v_sp2   BIT = 0; DECLARE @v_inv BIT = 0; DECLARE @v_mig BIT = 0;
DECLARE @verdict BIT;

IF EXISTS (SELECT 1 FROM sys.tables t JOIN sys.schemas s ON t.schema_id=s.schema_id WHERE s.name='ai' AND t.name='index_create_proposals') SET @v_tbl=1;
IF OBJECT_ID('ai.v_index_create_pending',  'V') IS NOT NULL SET @v_vw=1;
IF OBJECT_ID('ai.sp_scan_missing_indexes', 'P') IS NOT NULL SET @v_sp1=1;
IF OBJECT_ID('ai.sp_apply_index_proposal', 'P') IS NOT NULL SET @v_sp2=1;
IF EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-IDX-PROP-OK' AND is_active=1) SET @v_inv=1;
IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='454' AND success=1) SET @v_mig=1;

SET @verdict = CASE WHEN @v_tbl=1 AND @v_vw=1 AND @v_sp1=1 AND @v_sp2=1 AND @v_inv=1 AND @v_mig=1 THEN 1 ELSE 0 END;

PRINT N'V454 VERDICT: ' + CASE @verdict WHEN 1 THEN 'PASS ✓ — AI Auto-Tuner Missing Index listo para HITL' ELSE 'FAIL ✗ — revisar capas anteriores' END;
PRINT N'════════════════════════════════════════════════════════════════';
PRINT N'V454 END ' + CONVERT(NVARCHAR(30), SYSUTCDATETIME(), 126);
GO
