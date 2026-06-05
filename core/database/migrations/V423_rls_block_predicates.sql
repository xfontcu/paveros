-- =============================================================================
-- V423 — RLS BLOCK predicates: cierre constitucional multi-tenant (v2 2026-05-24)
-- =============================================================================
-- Autor: SONNET-V423 (2026-05-24)
-- ADR ref: feedback_principio_staff_caja_cupula (2026-05-24)
-- Forense ref: F3 P0-10 — 0 BLOCK predicates en 398 policies (100% solo FILTER)
--
-- PROBLEMA: FILTER predicate bloquea SELECT cross-tenant, pero NO bloquea
--   INSERT / UPDATE / DELETE cross-tenant. Un atacante con company_id=EmpresaA
--   puede insertar filas con company_id=EmpresaB, violando el principio
--   constitucional staff<->caja<->cupula para Paver/Relem/Fontime.
--
-- SOLUCION: Anadir 4 BLOCK predicates por tabla:
--   AFTER INSERT  — bloquea insertar fila con company_id ajeno
--   AFTER UPDATE  — bloquea que el resultado de un UPDATE quede en tenant ajeno
--   BEFORE UPDATE — bloquea actualizar fila de tenant ajeno
--   BEFORE DELETE — bloquea borrar fila de tenant ajeno
--
-- OBJETIVOS:
--   1. ADD BLOCK PREDICATE a las 398 policies existentes (todas FILTER).
--      - 395 policies con fn_rls_filter_by_company_guid (schema dbo)
--      - 3 policies dome_biometric con sus propias funciones
--      -> 398 x 4 = 1592 BLOCK predicates nuevos (objetivo)
--   2. CREATE SECURITY POLICY para 26 tablas company_id SIN policy:
--      FILTER + 4 BLOCK en una sola sentencia.
--      -> 26 x 5 = 130 predicates nuevos
--   3. Invariante INV-RLS-BLOCK-COV: 0 tablas company_id sin BLOCK.
--   4. Registro migration_history V423.
--
-- IDEMPOTENTE: skip si BLOCK ya existe para esa (policy, tabla, operacion).
-- TRY/CATCH individual por tabla: error en una tabla no para las demas.
-- SIN transaccion global: cada ALTER es auto-commit.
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

DECLARE @start DATETIME2 = SYSUTCDATETIME();
DECLARE @errcount    INT = 0;
DECLARE @addcount    INT = 0;
DECLARE @skipcount   INT = 0;
DECLARE @createcount INT = 0;
DECLARE @log NVARCHAR(MAX) = N'';

PRINT N'================================================================';
PRINT N'V423 START ' + CONVERT(VARCHAR(30), @start, 121);
PRINT N'================================================================';

-- ─────────────────────────────────────────────────────────────────────────────
-- PRE-CHECK 1: fn_rls_filter_by_company_guid debe existir
-- ─────────────────────────────────────────────────────────────────────────────
IF OBJECT_ID('dbo.fn_rls_filter_by_company_guid') IS NULL
    THROW 50001, 'PRECHECK FAIL: dbo.fn_rls_filter_by_company_guid no existe', 1;

PRINT N'  [OK] fn_rls_filter_by_company_guid existe';

-- PRE-CHECK 2: estado pre-migration
DECLARE @filters_pre   INT = (SELECT COUNT(*) FROM sys.security_predicates WHERE predicate_type = 0);
DECLARE @blocks_pre    INT = (SELECT COUNT(*) FROM sys.security_predicates WHERE predicate_type = 1);
DECLARE @policies_pre  INT = (SELECT COUNT(DISTINCT object_id) FROM sys.security_predicates WHERE predicate_type = 0);

PRINT N'PRE: filters=' + CAST(@filters_pre AS VARCHAR(10))
    + ', blocks=' + CAST(@blocks_pre AS VARCHAR(10))
    + ', policies_with_filter=' + CAST(@policies_pre AS VARCHAR(10));

-- ─────────────────────────────────────────────────────────────────────────────
-- BLOQUE 1: ADD 4 BLOCK PREDICATES a las 398 policies existentes
-- ─────────────────────────────────────────────────────────────────────────────
PRINT N'';
PRINT N'── BLOQUE 1: ADD BLOCK a policies existentes ────────────────';

DECLARE @policy        SYSNAME;
DECLARE @policy_schema SYSNAME;   -- schema de la security_policy (dbo o dome_biometric)
DECLARE @schema_n      SYSNAME;   -- schema de la tabla destino
DECLARE @table_n       SYSNAME;
DECLARE @pred_def      NVARCHAR(MAX);
DECLARE @fn_schema     SYSNAME;
DECLARE @fn_name       SYSNAME;
DECLARE @col_name      NVARCHAR(200);
DECLARE @is_enabled    BIT;
DECLARE @sql           NVARCHAR(MAX);
DECLARE @op_name       NVARCHAR(20);

-- Cursor: todas las policies con FILTER predicate existente
-- EXCLUYE temporal HISTORY_TABLEs (temporal_type=1): SQL Server no permite BLOCK predicates
-- en history tables porque el motor temporal gestiona su escritura directamente.
-- La cobertura BLOCK de escritura la da la tabla principal system-versioned.
DECLARE c1 CURSOR LOCAL FAST_FORWARD FOR
    SELECT
        sp.name                    AS policy_name,
        SCHEMA_NAME(sp.schema_id)  AS policy_schema,
        SCHEMA_NAME(t.schema_id)   AS schema_name,
        t.name                     AS table_name,
        spred.predicate_definition,
        sp.is_enabled
    FROM sys.security_policies sp
    JOIN sys.security_predicates spred ON spred.object_id = sp.object_id
    JOIN sys.tables t ON t.object_id = spred.target_object_id
    WHERE spred.predicate_type = 0       -- solo FILTER existentes
      AND t.temporal_type <> 1           -- excluir HISTORY_TABLE (no admiten BLOCK)
    ORDER BY sp.name;

OPEN c1;
FETCH NEXT FROM c1 INTO @policy, @policy_schema, @schema_n, @table_n, @pred_def, @is_enabled;

WHILE @@FETCH_STATUS = 0
BEGIN
    -- ── Extraer schema de funcion, nombre de funcion y columna ──────────────
    -- Formato predicate_definition: ([fn_schema].[fn_name]([col_name]))
    -- Ejemplo: ([dbo].[fn_rls_filter_by_company_guid]([company_id]))
    -- Ejemplo: ([dome_biometric].[fn_rls_biometric_enrollments]([company_id]))

    -- fn_schema: primer token entre corchetes
    SET @fn_schema = SUBSTRING(@pred_def,
        CHARINDEX('[', @pred_def) + 1,
        CHARINDEX(']', @pred_def) - CHARINDEX('[', @pred_def) - 1
    );

    -- fn_name: segundo par de corchetes (tras ].[)
    DECLARE @pos1 INT = CHARINDEX('].[', @pred_def) + 3;
    DECLARE @pos2 INT = CHARINDEX(']', @pred_def, @pos1) - 1;
    SET @fn_name = SUBSTRING(@pred_def, @pos1, @pos2 - @pos1 + 1);

    -- col_name: argumento dentro del ultimo ([col])
    DECLARE @col_start INT = CHARINDEX('([', @pred_def, @pos2) + 2;
    DECLARE @col_end   INT = CHARINDEX('])', @pred_def, @col_start) - 1;
    SET @col_name = SUBSTRING(@pred_def, @col_start, @col_end - @col_start + 1);

    -- ── Habilitar policy si esta desactivada ────────────────────────────────
    IF @is_enabled = 0
    BEGIN
        BEGIN TRY
            SET @sql = N'ALTER SECURITY POLICY ['
                + @policy_schema + N'].[' + @policy + N'] WITH (STATE = ON);';
            EXEC sp_executesql @sql;
            PRINT N'  [~] Policy [' + @policy_schema + N'].[' + @policy + N'] habilitada (estaba OFF)';
        END TRY
        BEGIN CATCH
            SET @errcount += 1;
            SET @log += N'ENABLE [' + @policy_schema + N'].[' + @policy + N']: '
                + ERROR_MESSAGE() + NCHAR(10);
            PRINT N'  [ERR] ENABLE [' + @policy + N']: ' + ERROR_MESSAGE();
            FETCH NEXT FROM c1 INTO @policy, @policy_schema, @schema_n, @table_n, @pred_def, @is_enabled;
            CONTINUE;
        END CATCH;
    END

    -- ── Loop 4 operaciones BLOCK ─────────────────────────────────────────────
    -- sys.security_predicates.operation (verificado en PaverBD 2026-05-24):
    --   1 = AFTER INSERT
    --   2 = AFTER UPDATE
    --   3 = BEFORE UPDATE
    --   4 = BEFORE DELETE
    DECLARE @op_idx INT = 1;
    WHILE @op_idx <= 4
    BEGIN
        SELECT @op_name = CASE @op_idx
            WHEN 1 THEN N'AFTER INSERT'
            WHEN 2 THEN N'AFTER UPDATE'
            WHEN 3 THEN N'BEFORE UPDATE'
            WHEN 4 THEN N'BEFORE DELETE'
        END;

        -- operation codes reales: 1,2,3,4 (no 193-196)
        DECLARE @op_code TINYINT = @op_idx;  -- 1, 2, 3, 4

        -- Verificar si ya existe BLOCK para esta (policy, tabla, operacion)
        IF NOT EXISTS (
            SELECT 1
            FROM sys.security_predicates spb
            JOIN sys.security_policies   sp2 ON sp2.object_id = spb.object_id
            JOIN sys.tables              t2  ON t2.object_id  = spb.target_object_id
            WHERE sp2.name                   = @policy
              AND SCHEMA_NAME(sp2.schema_id) = @policy_schema
              AND t2.name                    = @table_n
              AND SCHEMA_NAME(t2.schema_id)  = @schema_n
              AND spb.predicate_type = 1     -- BLOCK
              AND spb.operation      = @op_code
        )
        BEGIN
            BEGIN TRY
                SET @sql = N'ALTER SECURITY POLICY ['
                    + @policy_schema + N'].[' + @policy + N'] '
                    + N'ADD BLOCK PREDICATE ['
                    + @fn_schema + N'].[' + @fn_name + N'](['
                    + @col_name + N']) ON ['
                    + @schema_n + N'].[' + @table_n + N'] '
                    + @op_name + N';';

                EXEC sp_executesql @sql;
                SET @addcount += 1;
            END TRY
            BEGIN CATCH
                SET @errcount += 1;
                SET @log += N'ADD BLOCK ' + @op_name + N' ['
                    + @policy_schema + N'].[' + @policy + N'] ['
                    + @schema_n + N'].[' + @table_n + N']: '
                    + ERROR_MESSAGE() + NCHAR(10);
                PRINT N'  [ERR] BLOCK ' + @op_name + N' [' + @schema_n + N'].[' + @table_n + N']: '
                    + ERROR_MESSAGE();
            END CATCH;
        END
        ELSE
        BEGIN
            SET @skipcount += 1;
        END

        SET @op_idx += 1;
    END  -- while op_idx

    FETCH NEXT FROM c1 INTO @policy, @policy_schema, @schema_n, @table_n, @pred_def, @is_enabled;
END

CLOSE c1; DEALLOCATE c1;

PRINT N'  Bloque 1: adds=' + CAST(@addcount AS VARCHAR(10))
    + ', skips=' + CAST(@skipcount AS VARCHAR(10))
    + ', errors=' + CAST(@errcount AS VARCHAR(10));

-- ─────────────────────────────────────────────────────────────────────────────
-- BLOQUE 2: CREATE SECURITY POLICY para tablas company_id SIN policy
-- ─────────────────────────────────────────────────────────────────────────────
PRINT N'';
PRINT N'── BLOQUE 2: CREATE policies para tablas sin cobertura ──────';

DECLARE @b2_schema  SYSNAME;
DECLARE @b2_table   SYSNAME;
DECLARE @b2_polname SYSNAME;

DECLARE c2 CURSOR LOCAL FAST_FORWARD FOR
    SELECT SCHEMA_NAME(t.schema_id) AS schema_name, t.name AS table_name
    FROM sys.columns c
    JOIN sys.tables t ON c.object_id = t.object_id
    WHERE c.name = 'company_id'
      AND t.is_ms_shipped = 0
      AND t.temporal_type <> 1   -- excluir HISTORY_TABLE (no admiten BLOCK ni CREATE POLICY con BLOCK)
      AND NOT EXISTS (
          SELECT 1 FROM sys.security_predicates sp
          WHERE sp.target_object_id = t.object_id
      )
    ORDER BY SCHEMA_NAME(t.schema_id), t.name;

OPEN c2;
FETCH NEXT FROM c2 INTO @b2_schema, @b2_table;

WHILE @@FETCH_STATUS = 0
BEGIN
    SET @b2_polname = N'sp_rls_' + @b2_schema + N'_' + @b2_table;
    IF LEN(@b2_polname) > 128
        SET @b2_polname = LEFT(@b2_polname, 128);

    IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name = @b2_polname)
    BEGIN
        BEGIN TRY
            SET @sql =
                N'CREATE SECURITY POLICY [' + @b2_polname + N']'
              + N' ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id])'
              + N'   ON [' + @b2_schema + N'].[' + @b2_table + N'],'
              + N' ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id])'
              + N'   ON [' + @b2_schema + N'].[' + @b2_table + N'] AFTER INSERT,'
              + N' ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id])'
              + N'   ON [' + @b2_schema + N'].[' + @b2_table + N'] AFTER UPDATE,'
              + N' ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id])'
              + N'   ON [' + @b2_schema + N'].[' + @b2_table + N'] BEFORE UPDATE,'
              + N' ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id])'
              + N'   ON [' + @b2_schema + N'].[' + @b2_table + N'] BEFORE DELETE'
              + N' WITH (STATE = ON, SCHEMABINDING = ON);';

            EXEC sp_executesql @sql;
            SET @createcount += 1;
            SET @addcount += 5;  -- 1 FILTER + 4 BLOCK
            PRINT N'  [+] CREATED [' + @b2_polname + N'] on ['
                + @b2_schema + N'].[' + @b2_table + N']';
        END TRY
        BEGIN CATCH
            SET @errcount += 1;
            SET @log += N'CREATE [' + @b2_polname + N']: '
                + ERROR_MESSAGE() + NCHAR(10);
            PRINT N'  [ERR] CREATE [' + @b2_schema + N'].[' + @b2_table + N']: '
                + ERROR_MESSAGE();
        END CATCH;
    END
    ELSE
    BEGIN
        SET @skipcount += 1;
        PRINT N'  [SKIP] [' + @b2_polname + N'] ya existe';
    END

    FETCH NEXT FROM c2 INTO @b2_schema, @b2_table;
END

CLOSE c2; DEALLOCATE c2;

PRINT N'  Bloque 2: created=' + CAST(@createcount AS VARCHAR(10))
    + ', errors=' + CAST(@errcount AS VARCHAR(10));

-- ─────────────────────────────────────────────────────────────────────────────
-- POST-CHECK
-- ─────────────────────────────────────────────────────────────────────────────
PRINT N'';
PRINT N'── POST-CHECK ───────────────────────────────────────────────';

DECLARE @filters_post  INT = (SELECT COUNT(*) FROM sys.security_predicates WHERE predicate_type = 0);
DECLARE @blocks_post   INT = (SELECT COUNT(*) FROM sys.security_predicates WHERE predicate_type = 1);

DECLARE @tables_company_total INT = (
    SELECT COUNT(DISTINCT t.object_id)
    FROM sys.columns c
    JOIN sys.tables t ON c.object_id = t.object_id
    WHERE c.name = 'company_id' AND t.is_ms_shipped = 0
);

-- BLOCK: excluir temporal HISTORY_TABLE (no admiten BLOCK, el motor las gestiona)
DECLARE @tables_no_block INT = (
    SELECT COUNT(DISTINCT t.object_id)
    FROM sys.columns c
    JOIN sys.tables t ON c.object_id = t.object_id
    WHERE c.name = 'company_id'
      AND t.is_ms_shipped = 0
      AND t.temporal_type <> 1   -- excluir HISTORY_TABLE
      AND NOT EXISTS (
          SELECT 1 FROM sys.security_predicates sp
          WHERE sp.target_object_id = t.object_id
            AND sp.predicate_type = 1
      )
);

-- FILTER: excluir HISTORY_TABLE (ya tienen FILTER via tabla principal o se omiten deliberadamente)
DECLARE @tables_no_filter INT = (
    SELECT COUNT(DISTINCT t.object_id)
    FROM sys.columns c
    JOIN sys.tables t ON c.object_id = t.object_id
    WHERE c.name = 'company_id'
      AND t.is_ms_shipped = 0
      AND t.temporal_type <> 1   -- excluir HISTORY_TABLE
      AND NOT EXISTS (
          SELECT 1 FROM sys.security_predicates sp
          WHERE sp.target_object_id = t.object_id
            AND sp.predicate_type = 0
      )
);

-- Contar history tables (informativo)
DECLARE @tables_history INT = (
    SELECT COUNT(DISTINCT t.object_id)
    FROM sys.columns c
    JOIN sys.tables t ON c.object_id = t.object_id
    WHERE c.name = 'company_id'
      AND t.is_ms_shipped = 0
      AND t.temporal_type = 1
);

PRINT N'POST: filters=' + CAST(@filters_post AS VARCHAR(10))
    + ', blocks=' + CAST(@blocks_post AS VARCHAR(10));
PRINT N'POST: tablas company_id total=' + CAST(@tables_company_total AS VARCHAR(10))
    + ', history_excluidas=' + CAST(@tables_history AS VARCHAR(10))
    + ', sin BLOCK (no-hist)=' + CAST(@tables_no_block AS VARCHAR(10))
    + ', sin FILTER (no-hist)=' + CAST(@tables_no_filter AS VARCHAR(10));

DECLARE @verdict_block  VARCHAR(4) = CASE WHEN @tables_no_block  = 0 THEN 'PASS' ELSE 'FAIL' END;
DECLARE @verdict_filter VARCHAR(4) = CASE WHEN @tables_no_filter = 0 THEN 'PASS' ELSE 'FAIL' END;
DECLARE @verdict_global VARCHAR(4) = CASE WHEN @errcount = 0
                                           AND @tables_no_block  = 0
                                           AND @tables_no_filter = 0
                                      THEN 'PASS' ELSE 'FAIL' END;

PRINT N'VERDICT BLOCK coverage : ' + @verdict_block;
PRINT N'VERDICT FILTER coverage: ' + @verdict_filter;
PRINT N'VERDICT GLOBAL         : ' + @verdict_global;

-- Listar tablas residuales (no-history) sin BLOCK si las hay
IF @tables_no_block > 0
BEGIN
    PRINT N'';
    PRINT N'  [WARN] Tablas no-History SIN BLOCK residual:';
    DECLARE c_warn CURSOR LOCAL FAST_FORWARD FOR
        SELECT SCHEMA_NAME(t.schema_id) + N'.' + t.name
        FROM sys.columns c
        JOIN sys.tables t ON c.object_id = t.object_id
        WHERE c.name = 'company_id'
          AND t.is_ms_shipped = 0
          AND t.temporal_type <> 1
          AND NOT EXISTS (
              SELECT 1 FROM sys.security_predicates sp
              WHERE sp.target_object_id = t.object_id
                AND sp.predicate_type = 1
          );
    DECLARE @warn_tbl NVARCHAR(200);
    OPEN c_warn; FETCH NEXT FROM c_warn INTO @warn_tbl;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        PRINT N'    - ' + @warn_tbl;
        FETCH NEXT FROM c_warn INTO @warn_tbl;
    END
    CLOSE c_warn; DEALLOCATE c_warn;
END

-- ─────────────────────────────────────────────────────────────────────────────
-- INVARIANTE INV-RLS-BLOCK-COV
-- ─────────────────────────────────────────────────────────────────────────────
PRINT N'';
PRINT N'── INVARIANTE INV-RLS-BLOCK-COV ─────────────────────────────';

IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-RLS-BLOCK-COV')
BEGIN
    BEGIN TRY
        INSERT INTO dbo.business_invariants
            (code, name, description, category, ers_section, biblia_reference,
             enforcement_mechanism, verification_query, violation_severity, is_active)
        VALUES
            ('INV-RLS-BLOCK-COV',
             N'Todas las tablas company_id tienen BLOCK predicate RLS',
             N'FILTER bloquea solo SELECT cross-tenant. '
             + N'Sin BLOCK, INSERT/UPDATE/DELETE pueden cruzar tenant violando el principio '
             + N'constitucional staff-caja-cupula (Paver/Relem/Fontime). '
             + N'V423 anade 4 BLOCK ops por tabla no-historical. '
             + N'HISTORY_TABLE (temporal_type=1) excluidas: el motor temporal gestiona '
             + N'su escritura; la cobertura la da la tabla system-versioned principal.',
             'seguridad',
             'ADR-009/V423',
             N'Forense F3 P0-10 (2026-05-24): 0 BLOCK predicates en 398 policies',
             N'sp_check_all_invariants nightly + scan sys.security_predicates',
             N'SELECT COUNT(*) AS violations FROM sys.columns c '
             + N'JOIN sys.tables t ON c.object_id=t.object_id '
             + N'WHERE c.name=''company_id'' AND t.is_ms_shipped=0 '
             + N'AND t.temporal_type<>1 '
             + N'AND NOT EXISTS ('
             + N'SELECT 1 FROM sys.security_predicates sp '
             + N'WHERE sp.target_object_id=t.object_id AND sp.predicate_type=1)',
             'CRITICAL', 1);
        PRINT N'  [+] INV-RLS-BLOCK-COV creado';
    END TRY
    BEGIN CATCH
        SET @errcount += 1;
        SET @log += N'CREATE INV-RLS-BLOCK-COV: ' + ERROR_MESSAGE() + NCHAR(10);
        PRINT N'  [ERR] INV-RLS-BLOCK-COV: ' + ERROR_MESSAGE();
    END CATCH;
END
ELSE
    PRINT N'  [=] INV-RLS-BLOCK-COV ya existia';

-- ─────────────────────────────────────────────────────────────────────────────
-- REGISTRO migration_history (idempotente)
-- ─────────────────────────────────────────────────────────────────────────────
PRINT N'';
PRINT N'── migration_history V423 ───────────────────────────────────';

-- Truncar @log a 1900 chars para caber en error_message nvarchar(2000)
DECLARE @log_trunc NVARCHAR(2000) = NULLIF(LEFT(@log, 1900), N'');
IF LEN(@log) > 1900 SET @log_trunc = LEFT(@log, 1900) + N'...[truncated]';

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '423')
BEGIN
    INSERT INTO dbo.migration_history
        (version, script_name, checksum, applied_by, applied_at, success, error_message)
    VALUES
        ('423', 'V423_rls_block_predicates.sql', 'sha256:pending',
         SUSER_SNAME(), SYSDATETIME(),
         CASE WHEN @errcount = 0 THEN 1 ELSE 0 END,
         @log_trunc);
    PRINT N'  [+] migration_history V423 registrado';
END
ELSE
BEGIN
    UPDATE dbo.migration_history
       SET success       = CASE WHEN @errcount = 0 THEN 1 ELSE 0 END,
           error_message = @log_trunc,
           modified_at   = SYSUTCDATETIME(),
           applied_at    = SYSDATETIME()
     WHERE version = '423';
    PRINT N'  [~] migration_history V423 actualizado';
END

-- ─────────────────────────────────────────────────────────────────────────────
-- RESULTADO FINAL
-- ─────────────────────────────────────────────────────────────────────────────
PRINT N'';
PRINT N'----------------------------------------------------------------';
DECLARE @elapsed_ms INT = DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME());
PRINT N'V423 END    ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121)
    + N' (elapsed ' + CAST(@elapsed_ms AS VARCHAR(20)) + N' ms'
    + N', adds=' + CAST(@addcount AS VARCHAR(10))
    + N', creates=' + CAST(@createcount AS VARCHAR(10))
    + N', skips=' + CAST(@skipcount AS VARCHAR(10))
    + N', errors=' + CAST(@errcount AS VARCHAR(10)) + N')';
PRINT N'================================================================';

IF @log <> N''
BEGIN
    PRINT N'';
    PRINT N'── ERRORES UNICOS ───────────────────────────────────────────';
    PRINT @log;
END

SELECT
    'V423_RESULT'                  AS k,
    @filters_pre                   AS filters_pre,
    @blocks_pre                    AS blocks_pre,
    @filters_post                  AS filters_post,
    @blocks_post                   AS blocks_post,
    @blocks_post - @blocks_pre     AS blocks_added,
    @addcount                      AS predicate_ops_added,
    @createcount                   AS policies_created,
    @skipcount                     AS skipped,
    @errcount                      AS errors,
    @tables_company_total          AS tables_company_id_total,
    @tables_history                AS tables_history_excluded,
    @tables_no_block               AS tables_without_block,
    @tables_no_filter              AS tables_without_filter,
    @verdict_block                 AS verdict_block_cov,
    @verdict_filter                AS verdict_filter_cov,
    @verdict_global                AS verdict_global,
    @elapsed_ms                    AS elapsed_ms;
GO
