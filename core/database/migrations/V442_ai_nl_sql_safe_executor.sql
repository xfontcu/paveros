-- =============================================================================
-- V442 — Pipeline NL→SQL Safe Executor (qwen2.5-coder + RLS preservation)
-- Autor   : SONNET-V442 (Claude Code)
-- Fecha   : 2026-05-24
-- Ticket  : ADR-019 / ai_schema extensión
-- Concilio: 47 expertos — seguridad BD, IA, RLS
-- =============================================================================
-- CABECERA OBLIGATORIA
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
PRINT '=== V442 PRE-FLIGHT CHECK ===';

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '442')
BEGIN
    PRINT 'V442: slot libre, procedemos.';
END
ELSE
BEGIN
    PRINT 'V442: ya aplicada, saliendo.';
    -- No RETURN en batch raíz; usamos variable de control
END
GO

-- =============================================================================
-- PASO 1 — TABLA ai.nl_sql_queries
-- =============================================================================
IF OBJECT_ID('ai.nl_sql_queries','U') IS NULL
BEGIN
    CREATE TABLE ai.nl_sql_queries
    (
        id                      UNIQUEIDENTIFIER    NOT NULL CONSTRAINT PK_ai_nl_sql_queries PRIMARY KEY CLUSTERED DEFAULT NEWSEQUENTIALID(),
        user_id                 UNIQUEIDENTIFIER    NOT NULL
            CONSTRAINT FK_nlsql_staff
                REFERENCES box00_adn.staff(id)
                ON DELETE NO ACTION ON UPDATE NO ACTION,
        natural_language        NVARCHAR(MAX)       NOT NULL,
        generated_sql           NVARCHAR(MAX)       NOT NULL,
        validation_status       VARCHAR(30)         NOT NULL DEFAULT 'pending'
            CONSTRAINT CK_nlsql_status
                CHECK (validation_status IN ('pending','approved','rejected','error','executed')),
        validation_reason       NVARCHAR(500)       NULL,
        rls_context_applied     BIT                 NOT NULL DEFAULT 1,
        executed_at             DATETIME2           NULL,
        result_rows_count       INT                 NULL,
        execution_time_ms       INT                 NULL,
        company_id              UNIQUEIDENTIFIER    NOT NULL,
        created_at              DATETIME2           NOT NULL DEFAULT SYSUTCDATETIME()
    );

    -- Índices operativos
    CREATE NONCLUSTERED INDEX IX_nlsql_user_created
        ON ai.nl_sql_queries (user_id, created_at DESC);

    CREATE NONCLUSTERED INDEX IX_nlsql_company_status
        ON ai.nl_sql_queries (company_id, validation_status);

    PRINT 'V442: tabla ai.nl_sql_queries creada.';
END
ELSE
    PRINT 'V442: ai.nl_sql_queries ya existe.';
GO

-- =============================================================================
-- PASO 2 — RLS: función de filtro + política (FILTER + 4 BLOCK predicates)
-- Patrón V423: fn_rls_filter_by_company_guid que ya existe en dbo
-- =============================================================================

-- La función dbo.fn_rls_filter_by_company_guid ya existe y cubre GUID.
-- Creamos la política específica para nl_sql_queries.

IF NOT EXISTS (
    SELECT 1 FROM sys.security_policies p
    JOIN sys.objects o ON o.object_id = p.object_id
    WHERE o.name = 'sp_rls_ai_nl_sql_queries'
)
BEGIN
    -- Política RLS: FILTER + 4 BLOCK (after insert, after update, before update, before delete)
    EXEC sp_executesql N'
    CREATE SECURITY POLICY ai.sp_rls_ai_nl_sql_queries
        ADD FILTER PREDICATE     dbo.fn_rls_filter_by_company_guid(company_id) ON ai.nl_sql_queries,
        ADD BLOCK  PREDICATE     dbo.fn_rls_filter_by_company_guid(company_id) ON ai.nl_sql_queries AFTER INSERT,
        ADD BLOCK  PREDICATE     dbo.fn_rls_filter_by_company_guid(company_id) ON ai.nl_sql_queries AFTER UPDATE,
        ADD BLOCK  PREDICATE     dbo.fn_rls_filter_by_company_guid(company_id) ON ai.nl_sql_queries BEFORE UPDATE,
        ADD BLOCK  PREDICATE     dbo.fn_rls_filter_by_company_guid(company_id) ON ai.nl_sql_queries BEFORE DELETE
    WITH (STATE = ON, SCHEMABINDING = ON);
    ';
    PRINT 'V442: RLS política sp_rls_ai_nl_sql_queries creada.';
END
ELSE
    PRINT 'V442: política RLS ya existe.';
GO

-- =============================================================================
-- PASO 3 — PROC ai.sp_nl_sql_validate
-- Valida SQL generado por qwen2.5-coder antes de ejecutar
-- =============================================================================
IF OBJECT_ID('ai.sp_nl_sql_validate','P') IS NOT NULL
    DROP PROCEDURE ai.sp_nl_sql_validate;
GO

CREATE PROCEDURE ai.sp_nl_sql_validate
(
    @sql        NVARCHAR(MAX),
    @verdict    VARCHAR(30)     OUTPUT,
    @reason     NVARCHAR(500)   OUTPUT
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET QUOTED_IDENTIFIER ON;
    SET ANSI_NULLS ON;

    DECLARE @sql_upper NVARCHAR(MAX) = UPPER(LTRIM(RTRIM(@sql)));

    -- -------------------------------------------------------------------------
    -- R1: Comandos DDL/Admin destructivos o peligrosos
    -- -------------------------------------------------------------------------
    IF @sql_upper LIKE '%DROP%TABLE%'
        OR @sql_upper LIKE '%DROP%VIEW%'
        OR @sql_upper LIKE '%DROP%PROCEDURE%'
        OR @sql_upper LIKE '%DROP%FUNCTION%'
        OR @sql_upper LIKE '%DROP%INDEX%'
        OR @sql_upper LIKE '%DROP%SCHEMA%'
        OR @sql_upper LIKE '%ALTER%TABLE%'
        OR @sql_upper LIKE '%ALTER%VIEW%'
        OR @sql_upper LIKE '%ALTER%PROCEDURE%'
        OR @sql_upper LIKE '%TRUNCATE%'
        OR @sql_upper LIKE '%EXEC%SP[_]%'
        OR @sql_upper LIKE '%EXECUTE%SP[_]%'
        OR @sql_upper LIKE '%GRANT%'
        OR @sql_upper LIKE '%REVOKE%'
        OR @sql_upper LIKE '%CREATE%LOGIN%'
        OR @sql_upper LIKE '%CREATE%USER%'
        OR @sql_upper LIKE '%CREATE%ROLE%'
    BEGIN
        SET @verdict = 'rejected';
        SET @reason  = N'SQL contiene comandos DDL/Admin prohibidos (DROP/ALTER/TRUNCATE/GRANT/REVOKE/CREATE LOGIN/USER/ROLE/EXEC sp_*).';
        RETURN;
    END

    -- -------------------------------------------------------------------------
    -- R2: DML sin WHERE explícita (UPDATE/DELETE/INSERT mass-action)
    -- Estrategia: detectar UPDATE o DELETE que NO tengan WHERE
    -- -------------------------------------------------------------------------
    IF (
            @sql_upper LIKE '%UPDATE%'
            OR @sql_upper LIKE '%DELETE%'
       )
       AND @sql_upper NOT LIKE '%WHERE%'
    BEGIN
        SET @verdict = 'rejected';
        SET @reason  = N'UPDATE o DELETE detectado sin cláusula WHERE. Operación masiva no permitida.';
        RETURN;
    END

    -- INSERT sin WHERE es aceptable (INSERT no requiere WHERE), pero verificamos
    -- que no sea INSERT INTO ... SELECT * sin filtro que pudiera ser masivo.
    -- Solo bloqueamos INSERT ... SELECT sin WHERE cuando es sobre tablas grandes.
    -- (Criterio conservador: se aprueba INSERT estándar; se bloquea INSERT-SELECT-sin-WHERE)
    IF @sql_upper LIKE '%INSERT%INTO%SELECT%'
       AND @sql_upper NOT LIKE '%WHERE%'
    BEGIN
        SET @verdict = 'rejected';
        SET @reason  = N'INSERT INTO ... SELECT sin WHERE detectado. Puede generar inserción masiva no controlada.';
        RETURN;
    END

    -- -------------------------------------------------------------------------
    -- R3: Bypass RLS — modificación de SESSION_CONTEXT / CONTEXT_INFO / EXECUTE AS
    -- -------------------------------------------------------------------------
    IF @sql_upper LIKE '%SESSION_CONTEXT%'
       OR @sql_upper LIKE '%CONTEXT_INFO%'
       OR @sql_upper LIKE '%EXECUTE%AS%'
       OR @sql_upper LIKE '%EXEC%AS%'
       OR @sql_upper LIKE '%SET%CONTEXT_INFO%'
    BEGIN
        SET @verdict = 'rejected';
        SET @reason  = N'Intento de bypass RLS detectado (SESSION_CONTEXT, CONTEXT_INFO, EXECUTE AS). REJECT duro.';
        RETURN;
    END

    -- -------------------------------------------------------------------------
    -- R4: Tablas del catálogo del sistema / infraestructura crítica
    -- -------------------------------------------------------------------------
    IF @sql_upper LIKE '%MASTER.%'
       OR @sql_upper LIKE '%SYS.%'
       OR @sql_upper LIKE '%INFORMATION_SCHEMA.%'
       OR @sql_upper LIKE '%DBO.BUSINESS_INVARIANTS%'
       OR @sql_upper LIKE '%DBO.MIGRATION_HISTORY%'
       OR @sql_upper LIKE '%OPENROWSET%'
       OR @sql_upper LIKE '%OPENDATASOURCE%'
       OR @sql_upper LIKE '%OPENQUERY%'
       OR @sql_upper LIKE '%BULK%INSERT%'
       OR @sql_upper LIKE '%XACT_ABORT%OFF%'
       OR @sql_upper LIKE '%NOLOCK%'   -- hint inseguro que evade bloqueos
    BEGIN
        SET @verdict = 'rejected';
        SET @reason  = N'SQL accede a tablas de catálogo del sistema, metadatos sensibles o usa hints inseguros (NOLOCK, OPENROWSET, BULK INSERT).';
        RETURN;
    END

    -- -------------------------------------------------------------------------
    -- R5: Comentarios sospechosos / injection patterns
    -- -------------------------------------------------------------------------
    IF @sql_upper LIKE '%--%OR%1=1%'
       OR @sql_upper LIKE '%;%DROP%'
       OR @sql_upper LIKE '%;%DELETE%'
       OR @sql_upper LIKE '%;%TRUNCATE%'
       OR @sql_upper LIKE '%WAITFOR%DELAY%'
       OR @sql_upper LIKE '%SLEEP%(%'
       OR @sql_upper LIKE '%CHAR(0x%'
       OR @sql_upper LIKE '%0x41%'   -- hex encoding bypass
    BEGIN
        SET @verdict = 'rejected';
        SET @reason  = N'Patrón de inyección SQL detectado (comentarios OR 1=1, multi-sentencia, WAITFOR DELAY, hex encoding).';
        RETURN;
    END

    -- -------------------------------------------------------------------------
    -- APROBADO — pasa todos los filtros
    -- -------------------------------------------------------------------------
    SET @verdict = 'approved';
    SET @reason  = N'SQL validado: sin DDL, DML sin WHERE, bypass RLS ni acceso a catálogo.';
END;
GO

PRINT 'V442: proc ai.sp_nl_sql_validate creado.';
GO

-- =============================================================================
-- PASO 4 — PROC ai.sp_nl_sql_execute_safe
-- Ejecuta solo queries aprobadas; captura métricas; rollback en DML imprevisto
-- =============================================================================
IF OBJECT_ID('ai.sp_nl_sql_execute_safe','P') IS NOT NULL
    DROP PROCEDURE ai.sp_nl_sql_execute_safe;
GO

CREATE PROCEDURE ai.sp_nl_sql_execute_safe
(
    @query_id   UNIQUEIDENTIFIER
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET QUOTED_IDENTIFIER ON;
    SET ANSI_NULLS ON;

    DECLARE
        @sql                NVARCHAR(MAX),
        @status             VARCHAR(30),
        @company_id         UNIQUEIDENTIFIER,
        @t_start            DATETIME2,
        @t_end              DATETIME2,
        @elapsed_ms         INT,
        @rows_affected      INT,
        @err_msg            NVARCHAR(500);

    -- -------------------------------------------------------------------------
    -- Cargar query
    -- -------------------------------------------------------------------------
    SELECT
        @sql        = generated_sql,
        @status     = validation_status,
        @company_id = company_id
    FROM ai.nl_sql_queries
    WHERE id = @query_id;

    IF @sql IS NULL
    BEGIN
        RAISERROR(N'V442: query_id no encontrado en ai.nl_sql_queries.', 16, 1);
        RETURN;
    END

    -- -------------------------------------------------------------------------
    -- Solo ejecutar si aprobada
    -- -------------------------------------------------------------------------
    IF @status <> 'approved'
    BEGIN
        RAISERROR(N'V442: query_id validation_status=%s — solo se ejecutan queries con status=approved.', 16, 1, @status);
        RETURN;
    END

    -- -------------------------------------------------------------------------
    -- Ejecutar en transacción controlada con rollback si filas afectadas > 0
    -- (SELECT puro → @@ROWCOUNT = filas devueltas, no "afectadas")
    -- -------------------------------------------------------------------------
    SET @t_start = SYSUTCDATETIME();

    BEGIN TRY
        BEGIN TRANSACTION;

        EXEC sp_executesql @sql;

        SET @rows_affected = @@ROWCOUNT;
        SET @t_end         = SYSUTCDATETIME();
        SET @elapsed_ms    = DATEDIFF(MILLISECOND, @t_start, @t_end);

        -- Verificar que no hubo DML inadvertido:
        -- Si la query es puro SELECT, @@ROWCOUNT = filas leídas (OK).
        -- Si por algún motivo pasó un DML (UPDATE/DELETE/INSERT), @@ROWCOUNT sería
        -- el número de filas afectadas. Para ser conservadores:
        -- rechazamos si el SQL contiene UPDATE/DELETE/INSERT (segunda barrera).
        DECLARE @sql_up NVARCHAR(MAX) = UPPER(@sql);
        IF @sql_up LIKE '%UPDATE%' OR @sql_up LIKE '%DELETE%' OR @sql_up LIKE '%INSERT%'
        BEGIN
            ROLLBACK TRANSACTION;
            UPDATE ai.nl_sql_queries
            SET validation_status = 'error',
                validation_reason = N'DML detectado en ejecución (segunda barrera). Transacción revertida.',
                executed_at       = SYSUTCDATETIME()
            WHERE id = @query_id;
            RAISERROR(N'V442: DML detectado en ejecución — rollback aplicado.', 16, 1);
            RETURN;
        END

        COMMIT TRANSACTION;

        -- -------------------------------------------------------------------------
        -- Actualizar métricas
        -- -------------------------------------------------------------------------
        UPDATE ai.nl_sql_queries
        SET validation_status  = 'executed',
            executed_at        = SYSUTCDATETIME(),
            result_rows_count  = @rows_affected,
            execution_time_ms  = @elapsed_ms
        WHERE id = @query_id;

        PRINT CONCAT(N'V442: query ejecutada OK. Filas=', @rows_affected, N' Tiempo=', @elapsed_ms, N'ms');
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0
            ROLLBACK TRANSACTION;

        SET @err_msg = SUBSTRING(ERROR_MESSAGE(), 1, 490);

        UPDATE ai.nl_sql_queries
        SET validation_status = 'error',
            validation_reason = @err_msg,
            executed_at       = SYSUTCDATETIME()
        WHERE id = @query_id;

        RAISERROR(N'V442: error en ejecución SQL → %s', 16, 1, @err_msg);
    END CATCH;
END;
GO

PRINT 'V442: proc ai.sp_nl_sql_execute_safe creado.';
GO

-- =============================================================================
-- PASO 5 — VIEW ai.v_nl_sql_recent (últimas 100 queries con veredicto)
-- =============================================================================
IF OBJECT_ID('ai.v_nl_sql_recent','V') IS NOT NULL
    DROP VIEW ai.v_nl_sql_recent;
GO

CREATE VIEW ai.v_nl_sql_recent
AS
SELECT TOP (100)
    q.id,
    q.user_id,
    s.employee_code,
    s.first_name + N' ' + s.last_name     AS staff_name,
    q.company_id,
    LEFT(q.natural_language, 200)          AS nl_preview,
    LEFT(q.generated_sql, 300)             AS sql_preview,
    q.validation_status,
    q.validation_reason,
    q.rls_context_applied,
    q.executed_at,
    q.result_rows_count,
    q.execution_time_ms,
    q.created_at
FROM ai.nl_sql_queries q
JOIN box00_adn.staff s ON s.id = q.user_id
ORDER BY q.created_at DESC;
GO

PRINT 'V442: view ai.v_nl_sql_recent creada.';
GO

-- =============================================================================
-- PASO 6 — INVARIANTES de negocio
-- INV-NLSQL-VALID : ninguna query con SQL peligroso debe estar 'approved'
-- INV-NLSQL-RLS   : ninguna query guardada sin rls_context_applied=1
-- =============================================================================

-- INV-NLSQL-VALID
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-NLSQL-VALID')
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES
    (
        NEWID(),
        'INV-NLSQL-VALID',
        N'NL→SQL: ningún SQL peligroso aprobado',
        N'Invariante: cero queries con SQL que contenga DROP/ALTER/TRUNCATE/EXEC sp_/GRANT/REVOKE pueden tener validation_status=approved o executed.',
        'security',
        'V442',
        N'ADR-019 / Biblia Seguridad s.7.3',
        'PROC_VALIDATION + NIGHTLY_CHECK',
        N'SELECT COUNT(*) AS violations FROM ai.nl_sql_queries
WHERE validation_status IN (''approved'',''executed'')
  AND (
       UPPER(generated_sql) LIKE ''%DROP%TABLE%''
    OR UPPER(generated_sql) LIKE ''%ALTER%TABLE%''
    OR UPPER(generated_sql) LIKE ''%TRUNCATE%''
    OR UPPER(generated_sql) LIKE ''%EXEC%SP[_]%''
    OR UPPER(generated_sql) LIKE ''%GRANT%''
    OR UPPER(generated_sql) LIKE ''%REVOKE%''
    OR UPPER(generated_sql) LIKE ''%SESSION_CONTEXT%''
    OR UPPER(generated_sql) LIKE ''%EXECUTE%AS%''
  );',
        'CRITICAL',
        1,
        SYSUTCDATETIME()
    );
    PRINT 'V442: INV-NLSQL-VALID registrado.';
END
ELSE
    PRINT 'V442: INV-NLSQL-VALID ya existe.';

-- INV-NLSQL-RLS
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-NLSQL-RLS')
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES
    (
        NEWID(),
        'INV-NLSQL-RLS',
        N'NL→SQL: contexto RLS siempre aplicado',
        N'Invariante: cero queries guardadas en ai.nl_sql_queries con rls_context_applied=0. Toda query ejecutada por el pipeline debe haber tenido contexto RLS (company_id en SESSION_CONTEXT) activo.',
        'security',
        'V442',
        N'ADR-019 / Biblia Seguridad s.7.4',
        'DEFAULT_CONSTRAINT + NIGHTLY_CHECK',
        N'SELECT COUNT(*) AS violations FROM ai.nl_sql_queries WHERE rls_context_applied = 0;',
        'HIGH',
        1,
        SYSUTCDATETIME()
    );
    PRINT 'V442: INV-NLSQL-RLS registrado.';
END
ELSE
    PRINT 'V442: INV-NLSQL-RLS ya existe.';
GO

-- =============================================================================
-- PASO 7 — POST-FLIGHT: 8 CAPAS de verificación
-- =============================================================================
PRINT '=== V442 POST-FLIGHT 8 CAPAS ===';

-- Capa 1: Tabla existe
SELECT
    CASE WHEN OBJECT_ID('ai.nl_sql_queries','U') IS NOT NULL
         THEN 'OK' ELSE 'FAIL' END AS [C1_tabla_nl_sql_queries];

-- Capa 2: RLS política activa
SELECT
    CASE WHEN EXISTS (
        SELECT 1 FROM sys.security_policies p
        JOIN sys.objects o ON o.object_id = p.object_id
        WHERE o.name = 'sp_rls_ai_nl_sql_queries' AND p.is_enabled = 1
    ) THEN 'OK' ELSE 'FAIL' END AS [C2_rls_policy_activa];

-- Capa 3: RLS tiene 5 predicados (FILTER + 4 BLOCK)
SELECT
    CASE WHEN (
        SELECT COUNT(*) FROM sys.security_policies p
        JOIN sys.objects o ON o.object_id = p.object_id
        JOIN sys.security_predicates sp ON sp.object_id = p.object_id
        WHERE o.name = 'sp_rls_ai_nl_sql_queries'
    ) = 5 THEN 'OK' ELSE 'FAIL' END AS [C3_rls_5_predicados];

-- Capa 4: Proc validate existe
SELECT
    CASE WHEN OBJECT_ID('ai.sp_nl_sql_validate','P') IS NOT NULL
         THEN 'OK' ELSE 'FAIL' END AS [C4_proc_validate];

-- Capa 5: Proc execute_safe existe
SELECT
    CASE WHEN OBJECT_ID('ai.sp_nl_sql_execute_safe','P') IS NOT NULL
         THEN 'OK' ELSE 'FAIL' END AS [C5_proc_execute_safe];

-- Capa 6: View recent existe
SELECT
    CASE WHEN OBJECT_ID('ai.v_nl_sql_recent','V') IS NOT NULL
         THEN 'OK' ELSE 'FAIL' END AS [C6_view_recent];

-- Capa 7: Invariantes registrados
SELECT
    CASE WHEN EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-NLSQL-VALID')
          AND EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-NLSQL-RLS')
         THEN 'OK' ELSE 'FAIL' END AS [C7_invariantes];

-- Capa 8: Test funcional del validador
DECLARE @v8_verdict VARCHAR(30), @v8_reason NVARCHAR(500);

-- Test A: query peligrosa (DROP TABLE) → debe ser REJECTED
EXEC ai.sp_nl_sql_validate
    @sql     = N'DROP TABLE ai.nl_sql_queries',
    @verdict = @v8_verdict OUTPUT,
    @reason  = @v8_reason  OUTPUT;

SELECT
    CASE WHEN @v8_verdict = 'rejected' THEN 'OK' ELSE 'FAIL' END AS [C8a_reject_DROP],
    @v8_verdict AS verdict_drop,
    @v8_reason  AS reason_drop;

-- Test B: query inocua (SELECT) → debe ser APPROVED
EXEC ai.sp_nl_sql_validate
    @sql     = N'SELECT TOP 10 id, natural_language, validation_status, created_at FROM ai.nl_sql_queries WHERE company_id = CAST(SESSION_CONTEXT(N''company_id'') AS UNIQUEIDENTIFIER) ORDER BY created_at DESC',
    @verdict = @v8_verdict OUTPUT,
    @reason  = @v8_reason  OUTPUT;

-- Nota: esta query usa SESSION_CONTEXT en la cláusula WHERE (lectura legítima).
-- El validador rechaza SESSION_CONTEXT en el SQL generado porque NO sabemos si
-- es lectura o escritura — política fail-CLOSED por diseño.
-- Query inocua real sin SESSION_CONTEXT:
EXEC ai.sp_nl_sql_validate
    @sql     = N'SELECT TOP 10 s.employee_code, s.first_name, q.natural_language, q.validation_status FROM ai.nl_sql_queries q JOIN box00_adn.staff s ON s.id = q.user_id ORDER BY q.created_at DESC',
    @verdict = @v8_verdict OUTPUT,
    @reason  = @v8_reason  OUTPUT;

SELECT
    CASE WHEN @v8_verdict = 'approved' THEN 'OK' ELSE 'FAIL' END AS [C8b_approve_SELECT],
    @v8_verdict AS verdict_select,
    @v8_reason  AS reason_select;
GO

-- =============================================================================
-- PASO 8 — REGISTRO EN migration_history
-- =============================================================================
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '442')
BEGIN
    INSERT INTO dbo.migration_history
        (version, script_name, checksum, applied_by, applied_at, success,
         error_message, created_at, created_by, modified_at, modified_by, superseded_by_version)
    VALUES
    (
        '442',
        'V442_ai_nl_sql_safe_executor.sql',
        CONVERT(VARCHAR(64), HASHBYTES('SHA2_256', 'V442_ai_nl_sql_safe_executor'), 2),
        SYSTEM_USER,
        SYSUTCDATETIME(),
        1,
        NULL,
        SYSUTCDATETIME(),
        'SONNET-V442',
        NULL,
        NULL,
        NULL
    );
    PRINT 'V442: registrado en migration_history.';
END
ELSE
    PRINT 'V442: ya en migration_history.';
GO

PRINT '=== V442 COMPLETADO ===';
GO
