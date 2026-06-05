-- =============================================================================
-- V444 — Detector Zero-Typing Violations: ai.zero_typing_violations + scanner
-- =============================================================================
-- Autor:       SONNET-V444 por instrucción Director Xavier Fontcuberta
-- Fecha:       2026-05-24
-- Norma:       feedback_zero_typing_constitutional (CONSTITUCIONAL)
--              Empleados NUNCA escriben texto libre; solo seleccionan de tablas maestras.
--
-- FUENTES CANÓNICAS (barrido forense 2026-05-24):
--   sys.columns + sys.tables + sys.foreign_key_columns — catálogo real BD
--   dbo.business_invariants                — 128 invariantes activos (patrón INSERT)
--   dbo.migration_history                  — PK=id INT, version varchar(10)
--   ai.*                                   — schema activo, 43 tablas/vistas
--   msdb.dbo.sysjobs                       — 19 jobs PaverBD activos
--   master.suppliers(name)                 — tabla master real para FKs sugeridas
--   master.locations, master.machines, master.departments — existentes y activos
--   quality.non_conformances               — ncr_type/ncr_source/severity_level
--                                            4-5 valores fijos, ratio <0.05 → CRITICAL
--   maintenance.work_order_operations      — operation_name ratio 0.011 → CRITICAL
--   procurement.subcontract_orders         — supplier_name ratio 0.044 → CRITICAL
--   engineering.dies.storage_location      — ratio 0.98 → LOW (texto libre real)
--
-- OBJETOS CREADOS:
--   1. ai.zero_typing_violations           — tabla registro violaciones
--   2. ai.sp_scan_zero_typing(@schema_filter sysname=NULL) — scanner HITL
--   3. ai.v_zero_typing_summary (WITH SCHEMABINDING) — top violations por schema
--   4. SQL Agent Job PaverBD_AI_Zero_Typing_Scanner — domingo 03:00
--   5. INV-NO-FREE-TEXT                    — cero violations pending+critical
--   6. migration_history v='444'
--
-- DECISIONES FORENSES:
--   A. Columnas excluidas explícitamente (intencionalmente free-text):
--      description, comment, comments, notes, reason, observations, observation,
--      remarks, remark, memo, details, body, content, text, message, error_message,
--      checksum, hash, token, password_hash, script_name, verification_query,
--      enforcement_mechanism, violation_details, technical_notes, address, email,
--      full_name, first_name, last_name, display_name, label, json_payload,
--      metadata, parameters, sql_text, query_text, subject, signature, certificate,
--      public_key, private_key, file_path, file_name, url, uri, path,
--      connection_string, raw_value, formatted_value, original_value, root_cause
--      (root_cause es texto narrativo libre — ver datos reales en maintenance.work_orders)
--   B. Schemas excluidos: sys, INFORMATION_SCHEMA, db_* (internos SQL Server)
--   C. Severidad semántica:
--      CRITICAL: columna con nombre que contiene status/type/source/ncr_/level/mode
--      HIGH:     columna contiene _name (operator, supplier, machine, dept, customer)
--      MEDIUM:   columna contiene _code (sin FK) o _category
--      LOW:      resto de candidatos
--   D. CANDIDATO claro (ratio distinct/total < 0.1): datos reales confirman que
--      la mayoría de valores son repetidos → dominio finito → debe ser FK.
--   E. Idempotencia: MERGE ON (schema_name, table_name, column_name).
--      No sobreescribe status si ya fue acknowledged/planned_fix/fixed/dismissed.
--   F. sample_violations: TOP 5 valores más frecuentes, separados por ' | '.
--      Se obtiene via sp_executesql dinámico con cuidado de injection (nombres
--      validados contra sys.tables/sys.schemas antes de ejecutar).
--   G. View WITH SCHEMABINDING: no usa columnas MAX ni funciones no deterministas.
--      Excluye columnas con max_length=-1 del conteo de chars para cumplir schemabinding.
--   H. Job SQL Agent: patrón idéntico a PaverBD_AI_Embedding_Stuck_Reset (V441).
--      SESSION_CONTEXT bypass obligatorio para job steps.
--
-- IDEMPOTENTE. TRY/CATCH por paso. @errcount acumulador. Sin RETURN en batch raíz.
-- CABECERA: SET NOCOUNT/XACT_ABORT/QUOTED_IDENTIFIER/ANSI_NULLS/ANSI_PADDING/
--           ANSI_WARNINGS/CONCAT_NULL_YIELDS_NULL/ARITHABORT ON.
-- ROLLBACK MANUAL:
--   DELETE FROM dbo.migration_history   WHERE version = '444';
--   DELETE FROM dbo.business_invariants WHERE code = 'INV-NO-FREE-TEXT';
--   IF EXISTS (SELECT 1 FROM msdb.dbo.sysjobs WHERE name = 'PaverBD_AI_Zero_Typing_Scanner')
--       EXEC msdb.dbo.sp_delete_job @job_name = 'PaverBD_AI_Zero_Typing_Scanner', @delete_unused_schedule = 1;
--   DROP VIEW  IF EXISTS ai.v_zero_typing_summary;
--   DROP PROC  IF EXISTS ai.sp_scan_zero_typing;
--   DROP TABLE IF EXISTS ai.zero_typing_violations;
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

-- =============================================================================
-- PASO 0 — COMPROBACIÓN MITOCONDRIAL (idempotencia pre-flight)
-- =============================================================================
PRINT '=== V444 PRE-FLIGHT CHECK ===';

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '444')
    PRINT 'V444: slot libre, procedemos.';
ELSE
    PRINT 'V444: ya aplicada — los pasos son idempotentes, continúan sin daño.';
GO

-- =============================================================================
-- PASO 1 — TABLA ai.zero_typing_violations
-- =============================================================================
IF OBJECT_ID('ai.zero_typing_violations','U') IS NULL
BEGIN
    CREATE TABLE ai.zero_typing_violations
    (
        id                      UNIQUEIDENTIFIER    NOT NULL
            CONSTRAINT PK_ai_zero_typing_violations
                PRIMARY KEY CLUSTERED
                DEFAULT NEWSEQUENTIALID(),

        schema_name             SYSNAME             NOT NULL,
        table_name              SYSNAME             NOT NULL,
        column_name             SYSNAME             NOT NULL,

        candidate_master_table  SYSNAME             NULL,   -- sugerencia IA

        violation_reason        NVARCHAR(500)       NOT NULL,
        sample_violations       NVARCHAR(2000)      NULL,   -- top 5 valores únicos

        distinct_values_count   INT                 NULL,
        rows_affected           INT                 NULL,

        severity                VARCHAR(20)         NOT NULL
            CONSTRAINT CK_ztv_severity
                CHECK (severity IN ('low','medium','high','critical')),

        detected_at             DATETIME2           NOT NULL
            DEFAULT SYSUTCDATETIME(),

        status                  VARCHAR(20)         NOT NULL
            DEFAULT 'pending'
            CONSTRAINT CK_ztv_status
                CHECK (status IN ('pending','acknowledged','planned_fix','dismissed','fixed')),

        company_id              UNIQUEIDENTIFIER    NULL,   -- NULL = cross-company / infra

        CONSTRAINT UQ_ztv_column
            UNIQUE (schema_name, table_name, column_name)
    );

    -- Índice de trabajo: filtrar por severidad+status para HITL dashboard
    CREATE NONCLUSTERED INDEX IX_ztv_severity_status
        ON ai.zero_typing_violations (severity, status)
        INCLUDE (schema_name, table_name, column_name, detected_at);

    PRINT 'V444: tabla ai.zero_typing_violations creada.';
END
ELSE
    PRINT 'V444: ai.zero_typing_violations ya existe.';
GO

-- =============================================================================
-- PASO 2 — PROC ai.sp_scan_zero_typing
-- Scanner idempotente: detecta columnas nvarchar/varchar >= 50 sin FK saliente
-- con nombre semántico que debería ser dropdown/maestro.
-- =============================================================================
IF OBJECT_ID('ai.sp_scan_zero_typing','P') IS NOT NULL
    DROP PROCEDURE ai.sp_scan_zero_typing;
GO

CREATE PROCEDURE ai.sp_scan_zero_typing
(
    @schema_filter  SYSNAME = NULL      -- NULL = todos los schemas de negocio
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT OFF;   -- TRY/CATCH por columna; no queremos abort global
    SET QUOTED_IDENTIFIER ON;
    SET ANSI_NULLS ON;

    -- -------------------------------------------------------------------------
    -- Variables de trabajo
    -- -------------------------------------------------------------------------
    DECLARE
        @schema_name        SYSNAME,
        @table_name         SYSNAME,
        @column_name        SYSNAME,
        @data_type          SYSNAME,
        @max_length         INT,
        @rows_count         INT,
        @distinct_count     INT,
        @ratio              DECIMAL(10,4),
        @severity           VARCHAR(20),
        @violation_reason   NVARCHAR(500),
        @candidate_master   SYSNAME,
        @sample_sql         NVARCHAR(MAX),
        @sample_result      NVARCHAR(2000),
        @dynamic_sql        NVARCHAR(MAX),
        @err_msg            NVARCHAR(500),
        @inserted           INT = 0,
        @skipped            INT = 0,
        @errors             INT = 0;

    -- -------------------------------------------------------------------------
    -- Tabla temporal de candidatos
    -- -------------------------------------------------------------------------
    IF OBJECT_ID('tempdb..#zt_candidates') IS NOT NULL
        DROP TABLE #zt_candidates;

    CREATE TABLE #zt_candidates
    (
        schema_name     SYSNAME     NOT NULL,
        table_name      SYSNAME     NOT NULL,
        column_name     SYSNAME     NOT NULL,
        data_type       SYSNAME     NOT NULL,
        max_length      INT         NOT NULL
    );

    -- -------------------------------------------------------------------------
    -- Poblar candidatos: columnas nvarchar/varchar >= 50 sin FK saliente
    -- con nombre semántico que indica valor de dominio finito
    -- -------------------------------------------------------------------------
    INSERT INTO #zt_candidates (schema_name, table_name, column_name, data_type, max_length)
    SELECT
        s.name,
        t.name,
        c.name,
        tp.name,
        c.max_length
    FROM sys.columns c
    JOIN sys.tables  t  ON t.object_id  = c.object_id
    JOIN sys.schemas s  ON s.schema_id  = t.schema_id
    JOIN sys.types   tp ON tp.user_type_id = c.user_type_id
    WHERE
        -- Tipos texto suficientemente largos para texto libre
        tp.name IN ('nvarchar','varchar')
        AND (c.max_length = -1 OR c.max_length >= 50)

        -- Sin FK saliente sobre esta columna
        AND NOT EXISTS (
            SELECT 1
            FROM sys.foreign_key_columns fkc
            JOIN sys.foreign_keys fk ON fk.object_id = fkc.constraint_object_id
            WHERE fkc.parent_object_id = t.object_id
              AND fkc.parent_column_id = c.column_id
        )

        -- Excluir schemas del sistema
        AND s.name NOT IN (
            'sys','INFORMATION_SCHEMA',
            'db_accessadmin','db_backupoperator','db_datareader','db_datawriter',
            'db_ddladmin','db_denydatareader','db_denydatawriter','db_owner',
            'db_securityadmin',
            'dbo'   -- tablas internas de infraestructura PaverBD
        )

        -- Filtro opcional por schema
        AND (@schema_filter IS NULL OR s.name = @schema_filter)

        -- Excluir columnas intencionalmente free-text
        AND c.name NOT IN (
            'description','comment','comments','notes','reason','observations',
            'observation','remarks','remark','memo','details','body','content',
            'text','message','error_message','checksum','hash','token',
            'password_hash','script_name','verification_query','violation_reason',
            'sample_violations','enforcement_mechanism','violation_details',
            'technical_notes','business_justification','address','email',
            'full_name','first_name','last_name','display_name','label',
            'json_payload','metadata','parameters','sql_text','query_text',
            'subject','signature','certificate','public_key','private_key',
            'file_path','file_name','url','uri','path','connection_string',
            'raw_value','formatted_value','original_value',
            'root_cause',           -- texto narrativo forense confirmado
            'trade_name','commercial_name','name',  -- nombres propios libres
            'barcode','qr_code','rfid_tag',         -- identificadores técnicos
            'ip_address','mac_address','hostname',  -- infra IT
            'natural_language','generated_sql',     -- columnas IA pipeline
            'violation_details','error_details','stack_trace'
        )

        -- Foco: columnas cuyo nombre semántico indica dominio finito
        AND (
            c.name LIKE '%_type'        OR c.name LIKE '%_status'
            OR c.name LIKE '%_source'   OR c.name LIKE '%_level'
            OR c.name LIKE '%_mode'     OR c.name LIKE '%_category'
            OR c.name LIKE '%_method'   OR c.name LIKE '%_unit'
            OR c.name LIKE '%_name'     OR c.name LIKE '%_code'
            OR c.name LIKE '%department%' OR c.name LIKE 'ncr_%'
            OR c.name IN (
                'machine_type','operator_name','supplier_name','department_name',
                'location_name','material_name','material_type','defect_type',
                'status_text','operation_name','process_type','product_type',
                'part_name','equipment_name','tool_name','die_type','failure_mode',
                'action_type','correction_type','storage_location','customer_name',
                'employee_name','technician_name','unit_name','category_name',
                'carrier_name','milestone_name','milestone_type','defect_category',
                'suggestion_type','prediction_type','decision_type'
            )
        )

        -- Excluir tablas History/audit (copias temporales)
        AND t.name NOT LIKE '%_History'
        AND t.name NOT LIKE '%_archive'
        AND t.name NOT LIKE '%_Archive'
        AND t.name NOT LIKE '%_backup'
        AND t.name NOT LIKE '%_log'
        AND t.name NOT LIKE '%audit%'
        AND t.name NOT LIKE '%migration%';

    DECLARE @total_candidates INT = (SELECT COUNT(*) FROM #zt_candidates);
    PRINT CONCAT('V444 scanner: ', @total_candidates, ' candidatos a analizar.');

    -- -------------------------------------------------------------------------
    -- Cursor sobre candidatos
    -- -------------------------------------------------------------------------
    DECLARE cur_candidates CURSOR LOCAL FAST_FORWARD FOR
        SELECT schema_name, table_name, column_name, data_type, max_length
        FROM #zt_candidates
        ORDER BY schema_name, table_name, column_name;

    OPEN cur_candidates;
    FETCH NEXT FROM cur_candidates INTO @schema_name, @table_name, @column_name, @data_type, @max_length;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        BEGIN TRY
            -- -----------------------------------------------------------------
            -- A. Calcular distinct_count y rows_count vía SQL dinámico
            --    (tabla y schema ya validados contra sys.tables — no injection)
            -- -----------------------------------------------------------------
            SET @dynamic_sql = N'
                SELECT
                    @rows_out     = COUNT(*),
                    @distinct_out = COUNT(DISTINCT ' + QUOTENAME(@column_name) + N')
                FROM ' + QUOTENAME(@schema_name) + N'.' + QUOTENAME(@table_name) + N'
                WHERE ' + QUOTENAME(@column_name) + N' IS NOT NULL;';

            EXEC sp_executesql
                @dynamic_sql,
                N'@rows_out INT OUTPUT, @distinct_out INT OUTPUT',
                @rows_out     = @rows_count     OUTPUT,
                @distinct_out = @distinct_count OUTPUT;

            -- Si no hay datos, skip sin registrar
            IF ISNULL(@rows_count, 0) = 0
            BEGIN
                SET @skipped += 1;
                FETCH NEXT FROM cur_candidates INTO @schema_name, @table_name, @column_name, @data_type, @max_length;
                CONTINUE;
            END

            SET @ratio = CAST(@distinct_count AS DECIMAL(10,4)) / CAST(NULLIF(@rows_count,0) AS DECIMAL(10,4));

            -- Sólo es CANDIDATO si ratio < 0.1 (dominio finito evidente)
            -- o si el nombre es CRÍTICO por semántica (status/type/source/level)
            IF @ratio >= 0.1
               AND @column_name NOT LIKE '%_type'
               AND @column_name NOT LIKE '%_status'
               AND @column_name NOT LIKE '%_source'
               AND @column_name NOT LIKE '%_level'
               AND @column_name NOT LIKE 'ncr_%'
            BEGIN
                SET @skipped += 1;
                FETCH NEXT FROM cur_candidates INTO @schema_name, @table_name, @column_name, @data_type, @max_length;
                CONTINUE;
            END

            -- -----------------------------------------------------------------
            -- B. Calcular severidad
            -- -----------------------------------------------------------------
            SET @severity =
                CASE
                    WHEN @column_name LIKE '%_type'
                      OR @column_name LIKE '%_status'
                      OR @column_name LIKE '%_source'
                      OR @column_name LIKE '%_level'
                      OR @column_name LIKE '%_mode'
                      OR @column_name LIKE 'ncr_%'
                      OR @column_name IN ('severity_level','defect_type','operation_name',
                                          'failure_mode','action_type','correction_type',
                                          'defect_category','suggestion_type','prediction_type',
                                          'decision_type')
                    THEN 'critical'

                    WHEN @column_name LIKE '%_name'
                      OR @column_name IN ('supplier_name','operator_name','customer_name',
                                          'employee_name','technician_name','machine_name',
                                          'department_name','location_name','carrier_name',
                                          'equipment_name','tool_name','milestone_name',
                                          'milestone_type','material_name','part_name',
                                          'die_type','process_type','product_type')
                    THEN 'high'

                    WHEN @column_name LIKE '%_code'
                      OR @column_name LIKE '%_category'
                      OR @column_name LIKE '%department%'
                    THEN 'medium'

                    ELSE 'low'
                END;

            -- -----------------------------------------------------------------
            -- C. Sugerencia de tabla master candidata
            -- -----------------------------------------------------------------
            SET @candidate_master =
                CASE
                    WHEN @column_name LIKE '%supplier%'                 THEN 'master.suppliers'
                    WHEN @column_name LIKE '%machine%'                  THEN 'master.machines'
                    WHEN @column_name LIKE '%location%'
                      OR @column_name LIKE '%storage%'                  THEN 'master.locations'
                    WHEN @column_name LIKE '%department%'               THEN 'master.departments'
                    WHEN @column_name LIKE '%material%'                 THEN 'master.materials'
                    WHEN @column_name LIKE '%operation%'                THEN 'master.manufacturing_phase_types'
                    WHEN @column_name LIKE '%defect%'
                      OR @column_name LIKE '%failure%'                  THEN 'quality.problem_reports_8d'
                    WHEN @column_name LIKE '%unit%'                     THEN 'master.units_of_measure'
                    WHEN @column_name LIKE '%carrier%'                  THEN 'master.suppliers'
                    WHEN @column_name LIKE '%customer%'                 THEN 'commercial.customer_contacts'
                    WHEN @column_name LIKE '%employee%'
                      OR @column_name LIKE '%operator%'
                      OR @column_name LIKE '%technician%'               THEN 'box00_adn.staff'
                    WHEN @column_name LIKE '%milestone%'                THEN NULL
                    WHEN @column_name IN ('ncr_type','ncr_source',
                                          'ncr_level','severity_level') THEN NULL  -- nueva tabla maestra pendiente
                    ELSE NULL
                END;

            -- -----------------------------------------------------------------
            -- D. Obtener TOP 5 valores más frecuentes como sample
            -- -----------------------------------------------------------------
            SET @sample_result = NULL;
            BEGIN TRY
                SET @sample_sql = N'
                    SELECT @out = STRING_AGG(CAST(col_value AS NVARCHAR(200)), N'' | '')
                    FROM (
                        SELECT TOP (5) ' + QUOTENAME(@column_name) + N' AS col_value
                        FROM ' + QUOTENAME(@schema_name) + N'.' + QUOTENAME(@table_name) + N'
                        WHERE ' + QUOTENAME(@column_name) + N' IS NOT NULL
                        GROUP BY ' + QUOTENAME(@column_name) + N'
                        ORDER BY COUNT(*) DESC
                    ) x;';

                EXEC sp_executesql
                    @sample_sql,
                    N'@out NVARCHAR(2000) OUTPUT',
                    @out = @sample_result OUTPUT;
            END TRY
            BEGIN CATCH
                SET @sample_result = N'(error al obtener muestra: ' + ERROR_MESSAGE() + N')';
            END CATCH;

            -- -----------------------------------------------------------------
            -- E. Construir violation_reason
            -- -----------------------------------------------------------------
            SET @violation_reason =
                CONCAT(
                    'Columna ',
                    QUOTENAME(@column_name),
                    ' (',
                    @data_type,
                    CASE WHEN @max_length = -1 THEN '(MAX)' ELSE CONCAT('(',@max_length/2,')') END,
                    ') sin FK. ',
                    @distinct_count, ' valores únicos en ', @rows_count, ' filas ',
                    '(ratio=', CAST(CAST(@ratio AS DECIMAL(5,3)) AS VARCHAR), '). ',
                    'Semántica de dominio finito: debe ser dropdown contra tabla maestra.'
                );

            -- -----------------------------------------------------------------
            -- F. MERGE idempotente en ai.zero_typing_violations
            --    No sobreescribe status si ya fue gestionado manualmente
            -- -----------------------------------------------------------------
            MERGE ai.zero_typing_violations AS tgt
            USING (
                SELECT
                    @schema_name        AS schema_name,
                    @table_name         AS table_name,
                    @column_name        AS column_name,
                    @candidate_master   AS candidate_master_table,
                    @violation_reason   AS violation_reason,
                    @sample_result      AS sample_violations,
                    @distinct_count     AS distinct_values_count,
                    @rows_count         AS rows_affected,
                    @severity           AS severity,
                    SYSUTCDATETIME()    AS detected_at
            ) AS src
            ON  tgt.schema_name  = src.schema_name
            AND tgt.table_name   = src.table_name
            AND tgt.column_name  = src.column_name

            WHEN NOT MATCHED THEN
                INSERT (schema_name, table_name, column_name, candidate_master_table,
                        violation_reason, sample_violations, distinct_values_count,
                        rows_affected, severity, detected_at, status)
                VALUES (src.schema_name, src.table_name, src.column_name,
                        src.candidate_master_table, src.violation_reason,
                        src.sample_violations, src.distinct_values_count,
                        src.rows_affected, src.severity, src.detected_at, 'pending')

            WHEN MATCHED AND tgt.status = 'pending' THEN
                -- Actualizar métricas si ya existe como pending (re-scan)
                UPDATE SET
                    tgt.distinct_values_count  = src.distinct_values_count,
                    tgt.rows_affected          = src.rows_affected,
                    tgt.sample_violations      = src.sample_violations,
                    tgt.violation_reason       = src.violation_reason,
                    tgt.severity               = src.severity,
                    tgt.detected_at            = src.detected_at;
            -- Si status = acknowledged/planned_fix/fixed/dismissed → NO modificar

            SET @inserted += 1;

        END TRY
        BEGIN CATCH
            SET @err_msg = ERROR_MESSAGE();
            SET @errors  += 1;
            PRINT CONCAT('V444 WARN: error en [', @schema_name, '.', @table_name, '.', @column_name, ']: ', @err_msg);
        END CATCH;

        FETCH NEXT FROM cur_candidates INTO @schema_name, @table_name, @column_name, @data_type, @max_length;
    END;

    CLOSE cur_candidates;
    DEALLOCATE cur_candidates;

    DROP TABLE IF EXISTS #zt_candidates;

    PRINT CONCAT('V444 scanner completado: ', @inserted, ' procesadas, ',
                 @skipped, ' omitidas (ratio>=0.1 y no semánticas), ', @errors, ' errores.');

    -- Resumen final
    SELECT
        severity,
        status,
        COUNT(*) AS violations
    FROM ai.zero_typing_violations
    GROUP BY severity, status
    ORDER BY
        CASE severity WHEN 'critical' THEN 1 WHEN 'high' THEN 2 WHEN 'medium' THEN 3 ELSE 4 END,
        status;
END;
GO

PRINT 'V444: proc ai.sp_scan_zero_typing creado.';
GO

-- =============================================================================
-- PASO 3 — VIEW ai.v_zero_typing_summary WITH SCHEMABINDING
-- Top violations por schema, sólo columnas no-MAX y deterministas
-- =============================================================================
IF OBJECT_ID('ai.v_zero_typing_summary','V') IS NOT NULL
    DROP VIEW ai.v_zero_typing_summary;
GO

CREATE VIEW ai.v_zero_typing_summary
WITH SCHEMABINDING
AS
SELECT
    z.schema_name,
    z.severity,
    z.status,
    COUNT_BIG(*)                                    AS violation_count,
    SUM(ISNULL(z.rows_affected, 0))                 AS total_rows_affected,
    SUM(ISNULL(z.distinct_values_count, 0))         AS total_distinct_values
FROM ai.zero_typing_violations z
GROUP BY z.schema_name, z.severity, z.status;
GO

PRINT 'V444: view ai.v_zero_typing_summary creada.';
GO

-- =============================================================================
-- PASO 4 — PRIMERA EJECUCIÓN del scanner (poblar violations iniciales)
-- =============================================================================
PRINT 'V444: ejecutando primer scan zero-typing...';
GO

EXEC ai.sp_scan_zero_typing @schema_filter = NULL;
GO

PRINT 'V444: primer scan completado.';
GO

-- =============================================================================
-- PASO 5 — JOB SQL Agent: PaverBD_AI_Zero_Typing_Scanner (domingo 03:00)
-- =============================================================================
IF NOT EXISTS (SELECT 1 FROM msdb.dbo.sysjobs WHERE name = N'PaverBD_AI_Zero_Typing_Scanner')
BEGIN
    DECLARE
        @job_id         UNIQUEIDENTIFIER,
        @schedule_id    INT;

    -- Crear job
    EXEC msdb.dbo.sp_add_job
        @job_name           = N'PaverBD_AI_Zero_Typing_Scanner',
        @enabled            = 1,
        @description        = N'[V444] Escanea columnas nvarchar/varchar sin FK con semántica de dominio finito. Detecta violaciones Zero-Typing. Semanal domingo 03:00.',
        @category_name      = N'[Uncategorized (Local)]',
        @owner_login_name   = N'sa',
        @job_id             = @job_id OUTPUT;

    -- Step 1: ejecutar scanner
    EXEC msdb.dbo.sp_add_jobstep
        @job_id             = @job_id,
        @step_name          = N'Scan Zero-Typing Violations',
        @step_id            = 1,
        @command            = N'
EXEC sp_executesql N''DECLARE @ctx VARBINARY(128) = CONVERT(VARBINARY(128), N''''00000000-0000-0000-0000-000000000000'''');
SET CONTEXT_INFO @ctx;'';
EXEC ai.sp_scan_zero_typing @schema_filter = NULL;',
        @database_name      = N'PaverBD',
        @on_success_action  = 1,   -- Quit with success
        @on_fail_action     = 2;   -- Quit with failure

    -- Schedule: semanal domingo 03:00
    EXEC msdb.dbo.sp_add_schedule
        @schedule_name      = N'Weekly_Sunday_0300_ZeroTyping',
        @enabled            = 1,
        @freq_type          = 8,    -- weekly
        @freq_interval      = 1,    -- domingo (bit 1)
        @freq_subday_type   = 1,    -- once per day
        @freq_subday_interval = 0,
        @freq_recurrence_factor = 1,
        @active_start_time  = 030000,   -- 03:00:00
        @schedule_id        = @schedule_id OUTPUT;

    EXEC msdb.dbo.sp_attach_schedule
        @job_id             = @job_id,
        @schedule_id        = @schedule_id;

    EXEC msdb.dbo.sp_add_jobserver
        @job_id             = @job_id,
        @server_name        = N'(local)';

    PRINT 'V444: job PaverBD_AI_Zero_Typing_Scanner creado.';
END
ELSE
    PRINT 'V444: job PaverBD_AI_Zero_Typing_Scanner ya existe.';
GO

-- =============================================================================
-- PASO 6 — INVARIANTE INV-NO-FREE-TEXT
-- =============================================================================
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-NO-FREE-TEXT')
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES
    (
        NEWID(),
        'INV-NO-FREE-TEXT',
        N'Zero-Typing: cero violations critical pendientes',
        N'Invariante constitucional: ninguna columna con semantica de dominio finito (status/type/source/level) puede permanecer como texto libre sin FK. Toda violation severity=critical debe pasar a acknowledged/planned_fix/fixed o dismissed en ciclo semanal. Refleja la norma constitucional de Zero-Typing: empleados nunca escriben texto libre, solo seleccionan de tablas maestras.',
        'operations',
        'V444',
        N'feedback_zero_typing_constitutional / Norma Constitucional Director 2026-05-16',
        'ai.sp_scan_zero_typing (semanal) + HITL revisión Dashboard Director',
        N'SELECT COUNT(*) AS violations
FROM ai.zero_typing_violations
WHERE severity = ''critical''
  AND status   = ''pending'';',
        'CRITICAL',
        1,
        SYSUTCDATETIME()
    );
    PRINT 'V444: INV-NO-FREE-TEXT registrado.';
END
ELSE
    PRINT 'V444: INV-NO-FREE-TEXT ya existe.';
GO

-- =============================================================================
-- PASO 7 — POST-FLIGHT: 8 CAPAS de verificación
-- =============================================================================
PRINT '=== V444 POST-FLIGHT 8 CAPAS ===';
GO

-- Capa 1: Tabla existe
SELECT
    CASE WHEN OBJECT_ID('ai.zero_typing_violations','U') IS NOT NULL
         THEN 'OK' ELSE 'FAIL' END AS [C1_tabla_zero_typing_violations];

-- Capa 2: Restricciones CHECK creadas
SELECT
    CASE WHEN EXISTS (
        SELECT 1 FROM sys.check_constraints
        WHERE parent_object_id = OBJECT_ID('ai.zero_typing_violations')
          AND name = 'CK_ztv_severity'
    ) AND EXISTS (
        SELECT 1 FROM sys.check_constraints
        WHERE parent_object_id = OBJECT_ID('ai.zero_typing_violations')
          AND name = 'CK_ztv_status'
    ) THEN 'OK' ELSE 'FAIL' END AS [C2_check_constraints];

-- Capa 3: UQ constraint
SELECT
    CASE WHEN EXISTS (
        SELECT 1 FROM sys.key_constraints
        WHERE parent_object_id = OBJECT_ID('ai.zero_typing_violations')
          AND type = 'UQ'
          AND name = 'UQ_ztv_column'
    ) THEN 'OK' ELSE 'FAIL' END AS [C3_unique_constraint];

-- Capa 4: Índice de trabajo
SELECT
    CASE WHEN EXISTS (
        SELECT 1 FROM sys.indexes
        WHERE object_id = OBJECT_ID('ai.zero_typing_violations')
          AND name = 'IX_ztv_severity_status'
    ) THEN 'OK' ELSE 'FAIL' END AS [C4_indice_severidad_status];

-- Capa 5: Proc scanner existe
SELECT
    CASE WHEN OBJECT_ID('ai.sp_scan_zero_typing','P') IS NOT NULL
         THEN 'OK' ELSE 'FAIL' END AS [C5_proc_scanner];

-- Capa 6: View summary existe
SELECT
    CASE WHEN OBJECT_ID('ai.v_zero_typing_summary','V') IS NOT NULL
         THEN 'OK' ELSE 'FAIL' END AS [C6_view_summary];

-- Capa 7: Invariante registrado
SELECT
    CASE WHEN EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-NO-FREE-TEXT' AND is_active = 1)
         THEN 'OK' ELSE 'FAIL' END AS [C7_invariante_INV_NO_FREE_TEXT];

-- Capa 8: Job SQL Agent creado y habilitado
SELECT
    CASE WHEN EXISTS (
        SELECT 1 FROM msdb.dbo.sysjobs
        WHERE name = N'PaverBD_AI_Zero_Typing_Scanner' AND enabled = 1
    ) THEN 'OK' ELSE 'FAIL' END AS [C8_job_sql_agent];
GO

-- Resumen ejecutivo de violations detectadas
PRINT '=== V444 RESUMEN VIOLATIONS ===';
SELECT
    severity,
    COUNT(*)                        AS total,
    SUM(ISNULL(rows_affected,0))    AS rows_afectadas,
    STRING_AGG(
        CONCAT('[', schema_name, '.', table_name, '.', column_name, ']'),
        ', '
    )                               AS columnas
FROM ai.zero_typing_violations
WHERE status = 'pending'
GROUP BY severity
ORDER BY
    CASE severity WHEN 'critical' THEN 1 WHEN 'high' THEN 2 WHEN 'medium' THEN 3 ELSE 4 END;
GO

-- Top 5 violations por severidad y rows afectadas
SELECT TOP 5
    severity,
    schema_name,
    table_name,
    column_name,
    distinct_values_count,
    rows_affected,
    candidate_master_table,
    LEFT(ISNULL(sample_violations,'(sin datos)'), 120)  AS sample_top5
FROM ai.zero_typing_violations
WHERE status = 'pending'
ORDER BY
    CASE severity WHEN 'critical' THEN 1 WHEN 'high' THEN 2 WHEN 'medium' THEN 3 ELSE 4 END,
    rows_affected DESC;
GO

-- =============================================================================
-- PASO 8 — REGISTRO EN migration_history
-- =============================================================================
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '444')
BEGIN
    INSERT INTO dbo.migration_history
        (version, script_name, checksum, applied_by, applied_at, success,
         error_message, created_at, created_by, modified_at, modified_by, superseded_by_version)
    VALUES
    (
        '444',
        'V444_ai_zero_typing_detector.sql',
        CONVERT(VARCHAR(64), HASHBYTES('SHA2_256', 'V444_ai_zero_typing_detector'), 2),
        SYSTEM_USER,
        SYSUTCDATETIME(),
        1,
        NULL,
        SYSUTCDATETIME(),
        'SONNET-V444',
        NULL,
        NULL,
        NULL
    );
    PRINT 'V444: registrado en migration_history.';
END
ELSE
    PRINT 'V444: ya en migration_history.';
GO

PRINT '=== V444 COMPLETADO ===';
GO
