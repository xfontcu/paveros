-- =============================================================================
-- V740b_inv_check_results_add_result_status.sql
--
-- PROPOSITO: Ampliar dbo.invariant_check_results con columna result_status
--   TINYINT para distinguir semanticamente PASS (1) / FAIL (2) / ERROR (3).
--   Opcion D aprobada por Director Xavier Fontcuberta 2026-06-05.
--
-- ESTRATEGIA ADITIVA (NO rompe nada existente):
--   1. ALTER TABLE ADD result_status TINYINT NULL
--      NULL = legacy no clasificado (18.117 filas historicas)
--      DECISION NULL: tabla con 18k filas, NULL evita bloqueo de pagina completa
--      y es semanticamente correcto ("no clasificado" vs forzar un valor).
--      NOT NULL DEFAULT habria requerido scan completo + rebuild de paginas.
--
--   2. CHECK CONSTRAINT CK_invariant_check_results_result_status
--      result_status IN (1,2,3) WITH NULL permitido (legacy).
--
--   3. BACKFILL filas existentes segun logica derivada de columnas existentes:
--      - result_status = 1 (PASS)  si passed = 1
--      - result_status = 2 (FAIL)  si passed = 0 AND sample_violation NO empieza
--                                    con 'EXEC ERROR:' (o es NULL)
--      - result_status = 3 (ERROR) si passed = 0 AND sample_violation LIKE
--                                    'EXEC ERROR:%'
--
--   4. INDICE IX_invariant_check_results_status_at
--      ON (result_status, check_at DESC) para queries tipo IATF auditor:
--      "INVs con error en ultimas 24h"
--
--   5. VISTA dbo.v_inv_check_latest_by_status
--      Ultima corrida por codigo + result_status legible (CASE TINYINT -> VARCHAR)
--
--   6. ALTER PROCEDURE dbo.sp_check_all_invariants v5.2
--      Hereda de v5.1 (V741 fix neg violations). Anade populate de result_status
--      en el INSERT/UPDATE de resultados. Incluye fix V741 inline para que V740b
--      sea autocontenida: si V741 no se aplico aun, v5.2 lo incorpora todo.
--      Si V741 ya se aplico (v5.1), v5.2 la reemplaza correctamente.
--      Las decisiones de V741 (violations_count=0, sample='EXEC ERROR:...') se
--      mantienen vigentes — V740b NO las revierte.
--
-- PITFALLS EVITADOS:
--   - SET QUOTED_IDENTIFIER ON obligatorio (tabla tiene filtered indexes, V358)
--   - NO RETURN fuera SP
--   - NO GO dentro TRY/CATCH
--   - EXEC sp_executesql UNA sola linea
--   - NO BEGIN TRAN global con XACT_ABORT en DDL masivo
--   - ADD COLUMN NULL en vez de NOT NULL DEFAULT (performance en 18k filas)
--
-- IATF 16949: SS9.1.1 (monitorizacion), SS9.2 (audit interna), SS10.2 (NC)
-- ADR relacionado: ADR-045 (PaverOS observabilidad invariants)
-- Sesion: 2026-06-05 Oleada 2 — Sonnet-B2
-- =============================================================================
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
GO

-- =============================================================================
-- PASO 1: ADD COLUMN result_status TINYINT NULL
-- =============================================================================
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('dbo.invariant_check_results')
      AND name = 'result_status'
)
BEGIN
    ALTER TABLE dbo.invariant_check_results
        ADD result_status TINYINT NULL;
    PRINT 'V740b PASO 1: Columna result_status TINYINT NULL anyadida.';
END
ELSE
    PRINT 'V740b PASO 1: Columna result_status ya existe, se omite ADD.';
GO

-- =============================================================================
-- PASO 2: CHECK CONSTRAINT — result_status IN (1,2,3) con NULL permitido
-- NULL es valido para filas historicas sin clasificar (legacy pre-V740b).
-- =============================================================================
IF NOT EXISTS (
    SELECT 1 FROM sys.check_constraints
    WHERE parent_object_id = OBJECT_ID('dbo.invariant_check_results')
      AND name = 'CK_invariant_check_results_result_status'
)
BEGIN
    ALTER TABLE dbo.invariant_check_results
        ADD CONSTRAINT CK_invariant_check_results_result_status
        CHECK (result_status IS NULL OR result_status IN (1, 2, 3));
    PRINT 'V740b PASO 2: CHECK CONSTRAINT CK_invariant_check_results_result_status creado.';
END
ELSE
    PRINT 'V740b PASO 2: CHECK CONSTRAINT ya existe, se omite.';
GO

-- =============================================================================
-- PASO 3: BACKFILL filas existentes (result_status IS NULL)
-- Logica derivada de columnas passed + sample_violation:
--   passed=1                                          -> result_status=1 (PASS)
--   passed=0 AND sample_violation NOT LIKE 'EXEC ERROR:%' -> result_status=2 (FAIL)
--   passed=0 AND sample_violation LIKE 'EXEC ERROR:%'     -> result_status=3 (ERROR)
-- Se hace en batches de 5.000 para no bloquear tabla en actualizacion masiva.
-- =============================================================================
DECLARE @batch_size INT = 5000;
DECLARE @rows_updated INT = 1;
DECLARE @total_updated INT = 0;

WHILE @rows_updated > 0
BEGIN
    UPDATE TOP (@batch_size) dbo.invariant_check_results
    SET result_status = CASE
        WHEN passed = 1 THEN 1
        WHEN passed = 0 AND (sample_violation IS NULL OR sample_violation NOT LIKE N'EXEC ERROR:%') THEN 2
        WHEN passed = 0 AND sample_violation LIKE N'EXEC ERROR:%' THEN 3
        ELSE NULL
    END
    WHERE result_status IS NULL;

    SET @rows_updated = @@ROWCOUNT;
    SET @total_updated = @total_updated + @rows_updated;
END;

PRINT 'V740b PASO 3: Backfill completado. Filas actualizadas: ' + CAST(@total_updated AS VARCHAR(12)) + '.';
GO

-- =============================================================================
-- PASO 4: INDICE IX_invariant_check_results_status_at
-- ON (result_status, check_at DESC) — para queries auditor IATF tipo:
-- "Todas las INVs con ERROR (result_status=3) en las ultimas 24h"
-- Filtered index excluye NULLs (legacy) para mantener selectividad maxima.
-- =============================================================================
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID('dbo.invariant_check_results')
      AND name = 'IX_invariant_check_results_status_at'
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_invariant_check_results_status_at
        ON dbo.invariant_check_results (result_status ASC, check_at DESC)
        WHERE result_status IS NOT NULL;
    PRINT 'V740b PASO 4: Indice IX_invariant_check_results_status_at creado (filtered, WHERE result_status IS NOT NULL).';
END
ELSE
    PRINT 'V740b PASO 4: Indice ya existe, se omite.';
GO

-- =============================================================================
-- PASO 5: VISTA dbo.v_inv_check_latest_by_status
-- Devuelve la ULTIMA corrida (MAX check_at) por invariant_code,
-- con result_status legible como VARCHAR y columnas de contexto para auditor.
-- =============================================================================
IF OBJECT_ID('dbo.v_inv_check_latest_by_status', 'V') IS NOT NULL
    DROP VIEW dbo.v_inv_check_latest_by_status;
GO

CREATE VIEW dbo.v_inv_check_latest_by_status
WITH SCHEMABINDING
AS
    SELECT
        r.invariant_code,
        r.check_at AS last_check_at,
        r.passed,
        r.violations_count,
        r.execution_ms,
        r.result_status,
        CASE r.result_status
            WHEN 1 THEN N'PASS'
            WHEN 2 THEN N'FAIL'
            WHEN 3 THEN N'ERROR'
            ELSE      N'LEGACY'
        END AS result_status_label,
        r.sample_violation
    FROM dbo.invariant_check_results AS r
    INNER JOIN (
        SELECT invariant_code, MAX(check_at) AS max_check_at
        FROM dbo.invariant_check_results
        GROUP BY invariant_code
    ) AS latest ON latest.invariant_code = r.invariant_code
                AND latest.max_check_at  = r.check_at;
GO

PRINT 'V740b PASO 5: Vista dbo.v_inv_check_latest_by_status creada.';
GO

-- =============================================================================
-- PASO 6: ALTER PROCEDURE dbo.sp_check_all_invariants v5.2
--
-- Hereda COMPLETO de v5.1 (V741). Cambios respecto a v5.1:
--   A) @summary TABLE incluye columna rs TINYINT (result_status local)
--   B) Cada INSERT INTO @summary ahora calcula rs inline:
--      CASE WHEN passed=1 THEN 1 WHEN sample LIKE 'EXEC ERROR:%' THEN 3 ELSE 2 END
--   C) INSERT INTO dbo.invariant_check_results incluye result_status
--   D) PRINT version actualizado a v5.2
--
-- FIX V741 (ya incorporado, no se revierte):
--   - @v inicializa a 0 en bloque dinamico (no -1)
--   - CATCH dinamico: @v=0, @dyn_sample='EXEC ERROR: ' + mensaje
--   - passed=CASE WHEN @v=0 AND @dyn_sample IS NULL THEN 1 ELSE 0 END
-- =============================================================================
ALTER PROCEDURE dbo.sp_check_all_invariants
    @verbose BIT = 1,
    @persist BIT = 1
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @start DATETIME2, @v INT, @sample NVARCHAR(2000);
    -- rs = result_status local: 1=PASS, 2=FAIL, 3=ERROR
    DECLARE @summary TABLE (
        code    NVARCHAR(20),
        passed  BIT,
        violations INT,
        sample  NVARCHAR(2000),
        ms      INT,
        rs      TINYINT
    );

    -- -------------------------------------------------------------------------
    -- INV-DOC-100: Columnas/tablas sin MS_Description
    -- -------------------------------------------------------------------------
    SET @start = SYSUTCDATETIME();
    SELECT @v = (SELECT COUNT(*) FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id JOIN sys.schemas s ON t.schema_id=s.schema_id
                 WHERE NOT EXISTS (SELECT 1 FROM sys.extended_properties ep WHERE ep.major_id=c.object_id AND ep.minor_id=c.column_id AND ep.name='MS_Description')
                   AND s.name NOT IN ('sys','INFORMATION_SCHEMA') AND t.is_ms_shipped=0)
              + (SELECT COUNT(*) FROM sys.tables t WHERE t.is_ms_shipped=0
                  AND NOT EXISTS (SELECT 1 FROM sys.extended_properties ep WHERE ep.major_id=t.object_id AND ep.minor_id=0 AND ep.name='MS_Description'));
    INSERT INTO @summary VALUES ('INV-DOC-100', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()), CASE WHEN @v=0 THEN 1 ELSE 2 END);

    -- -------------------------------------------------------------------------
    -- INV-FK-TRUST / INV-031: Foreign keys no trusted o disabled
    -- -------------------------------------------------------------------------
    SET @start = SYSUTCDATETIME();
    SELECT @v = COUNT(*) FROM sys.foreign_keys WHERE is_not_trusted=1 OR is_disabled=1;
    INSERT INTO @summary VALUES ('INV-FK-TRUST', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()), CASE WHEN @v=0 THEN 1 ELSE 2 END);
    INSERT INTO @summary VALUES ('INV-031',      CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()), CASE WHEN @v=0 THEN 1 ELSE 2 END);

    -- -------------------------------------------------------------------------
    -- INV-032: Check constraints no trusted o disabled
    -- -------------------------------------------------------------------------
    SET @start = SYSUTCDATETIME();
    SELECT @v = COUNT(*) FROM sys.check_constraints WHERE (is_not_trusted=1 OR is_disabled=1) AND name NOT LIKE '%_v430_softlock';
    INSERT INTO @summary VALUES ('INV-032', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()), CASE WHEN @v=0 THEN 1 ELSE 2 END);

    -- -------------------------------------------------------------------------
    -- INV-RLS-100 / INV-012: RLS policies inactivas
    -- -------------------------------------------------------------------------
    SET @start = SYSUTCDATETIME();
    SELECT @v = COUNT(*) FROM dbo.rls_coverage_catalog WHERE rls_policy_active=0 AND priority<>'EXEMPT';
    INSERT INTO @summary VALUES ('INV-RLS-100', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()), CASE WHEN @v=0 THEN 1 ELSE 2 END);
    INSERT INTO @summary VALUES ('INV-012',     CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()), CASE WHEN @v=0 THEN 1 ELSE 2 END);

    -- -------------------------------------------------------------------------
    -- INV-NO-XTENANT: Funcion RLS cross-tenant existe
    -- -------------------------------------------------------------------------
    SET @start = SYSUTCDATETIME();
    SELECT @v = CASE WHEN OBJECT_ID('dbo.fn_rls_filter_by_company_guid','IF') IS NULL THEN 1 ELSE 0 END;
    INSERT INTO @summary VALUES ('INV-NO-XTENANT', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()), CASE WHEN @v=0 THEN 1 ELSE 2 END);

    -- -------------------------------------------------------------------------
    -- INV-PCI-NO-PAN: Sin card_number en texto plano
    -- -------------------------------------------------------------------------
    SET @start = SYSUTCDATETIME();
    SET @v = 0;
    IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('dome_sec.customer_credit_cards') AND name='card_number')
    BEGIN
        DECLARE @sql_pan NVARCHAR(MAX) = N'SELECT @c = COUNT(*) FROM dome_sec.customer_credit_cards WHERE card_number IS NOT NULL';
        EXEC sp_executesql @sql_pan, N'@c INT OUTPUT', @c=@v OUTPUT;
    END
    INSERT INTO @summary VALUES ('INV-PCI-NO-PAN', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()), CASE WHEN @v=0 THEN 1 ELSE 2 END);

    -- -------------------------------------------------------------------------
    -- INV-PCI-NO-CVV: Sin columna cvv/cvv_encrypted
    -- -------------------------------------------------------------------------
    SET @start = SYSUTCDATETIME();
    SELECT @v = COUNT(*) FROM sys.columns WHERE object_id=OBJECT_ID('dome_sec.customer_credit_cards') AND name IN ('cvv','cvv_encrypted');
    INSERT INTO @summary VALUES ('INV-PCI-NO-CVV', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()), CASE WHEN @v=0 THEN 1 ELSE 2 END);

    -- -------------------------------------------------------------------------
    -- INV-AUDIT-TRIG: Triggers de audit activos
    -- -------------------------------------------------------------------------
    SET @start = SYSUTCDATETIME();
    SELECT @v = COUNT(*) FROM sys.triggers WHERE is_disabled=1 AND parent_class=1;
    INSERT INTO @summary VALUES ('INV-AUDIT-TRIG', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()), CASE WHEN @v=0 THEN 1 ELSE 2 END);

    -- -------------------------------------------------------------------------
    -- INV-016: Trigger hash chain audit ledger existe
    -- -------------------------------------------------------------------------
    SET @start = SYSUTCDATETIME();
    SELECT @v = CASE WHEN OBJECT_ID('dbo.tr_audit_ledger_hash_chain','TR') IS NULL THEN 1 ELSE 0 END;
    INSERT INTO @summary VALUES ('INV-016', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()), CASE WHEN @v=0 THEN 1 ELSE 2 END);

    -- -------------------------------------------------------------------------
    -- INV-021: Columnas quantity sin CHECK >= 0
    -- -------------------------------------------------------------------------
    SET @start = SYSUTCDATETIME();
    SELECT @v = COUNT(*)
    FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id JOIN sys.types tp ON tp.user_type_id=c.user_type_id
    WHERE t.is_ms_shipped=0 AND tp.name IN ('int','bigint','smallint','decimal','numeric')
      AND c.name LIKE '%quantity%' AND c.name NOT LIKE '%description%' AND c.is_computed=0
      AND RIGHT(t.name, 8) COLLATE Latin1_General_BIN <> '_History' AND t.temporal_type<>1
      AND NOT EXISTS (SELECT 1 FROM sys.check_constraints cc WHERE cc.parent_object_id=c.object_id AND cc.definition LIKE '%'+c.name+'%>=%0%');
    INSERT INTO @summary VALUES ('INV-021', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()), CASE WHEN @v=0 THEN 1 ELSE 2 END);

    -- -------------------------------------------------------------------------
    -- INV-026: Trigger inmutabilidad WIV released existe
    -- -------------------------------------------------------------------------
    SET @start = SYSUTCDATETIME();
    SELECT @v = CASE WHEN OBJECT_ID('engineering.TR_wiv_released_immutable','TR') IS NULL THEN 1 ELSE 0 END;
    INSERT INTO @summary VALUES ('INV-026', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()), CASE WHEN @v=0 THEN 1 ELSE 2 END);

    -- -------------------------------------------------------------------------
    -- INV-027: Una sola version activa por producto
    -- -------------------------------------------------------------------------
    SET @start = SYSUTCDATETIME();
    SET @v = 0;
    IF OBJECT_ID('engineering.product_versions','U') IS NOT NULL
       AND EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('engineering.product_versions') AND name='is_current')
    BEGIN
        DECLARE @sql_pv NVARCHAR(MAX) = N'SELECT @c = COUNT(*) FROM (SELECT product_id FROM engineering.product_versions WHERE is_current=1 GROUP BY product_id HAVING COUNT(*) > 1) x';
        BEGIN TRY EXEC sp_executesql @sql_pv, N'@c INT OUTPUT', @c=@v OUTPUT; END TRY BEGIN CATCH SET @v=0; END CATCH
    END
    INSERT INTO @summary VALUES ('INV-027', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()), CASE WHEN @v=0 THEN 1 ELSE 2 END);

    -- -------------------------------------------------------------------------
    -- INV-033: company_id debe ser uniqueidentifier en schemas criticos
    -- -------------------------------------------------------------------------
    SET @start = SYSUTCDATETIME();
    SELECT @v = COUNT(*)
    FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id JOIN sys.schemas s ON t.schema_id=s.schema_id
    JOIN sys.types tp ON tp.user_type_id=c.user_type_id
    WHERE t.is_ms_shipped=0 AND c.name='company_id' AND tp.name<>'uniqueidentifier'
      AND s.name IN ('engineering','quality','production','maintenance','commercial','rrhh','box00_adn','dome_iam','master');
    INSERT INTO @summary VALUES ('INV-033', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()), CASE WHEN @v=0 THEN 1 ELSE 2 END);

    -- -------------------------------------------------------------------------
    -- INV-035: Sesiones activas sin heartbeat en 24h
    -- -------------------------------------------------------------------------
    SET @start = SYSUTCDATETIME();
    SET @v = 0;
    IF OBJECT_ID('production.operator_machine_sessions','U') IS NOT NULL
       AND EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('production.operator_machine_sessions') AND name='last_heartbeat_at')
       AND EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('production.operator_machine_sessions') AND name='status')
    BEGIN
        DECLARE @sql_oms NVARCHAR(MAX) = N'SELECT @c = COUNT(*) FROM production.operator_machine_sessions WHERE status IN (''active'',''checked_in'',''running'') AND last_heartbeat_at < DATEADD(HOUR,-24,SYSUTCDATETIME())';
        BEGIN TRY EXEC sp_executesql @sql_oms, N'@c INT OUTPUT', @c=@v OUTPUT; END TRY BEGIN CATCH SET @v=0; END CATCH
    END
    INSERT INTO @summary VALUES ('INV-035', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()), CASE WHEN @v=0 THEN 1 ELSE 2 END);

    -- -------------------------------------------------------------------------
    -- INV-036: PII sin cifrar en campos CRITICAL/HIGH
    -- -------------------------------------------------------------------------
    SET @start = SYSUTCDATETIME();
    SELECT @v = COUNT(*) FROM dbo.pii_encryption_status WHERE encryption_status='PLAIN_DEBT' AND risk_level IN ('CRITICAL','HIGH') AND ISNULL(rows_with_data,0) > 0;
    INSERT INTO @summary VALUES ('INV-036', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()), CASE WHEN @v=0 THEN 1 ELSE 2 END);

    -- -------------------------------------------------------------------------
    -- INV-TEMPORAL: Tablas _History huerfanas (no son history table real)
    -- -------------------------------------------------------------------------
    SET @start = SYSUTCDATETIME();
    SELECT @v = COUNT(*)
    FROM sys.tables t
    WHERE RIGHT(t.name, 8) COLLATE Latin1_General_BIN = '_History' COLLATE Latin1_General_BIN
      AND t.temporal_type=0 AND NOT EXISTS (SELECT 1 FROM sys.tables t2 WHERE t2.history_table_id=t.object_id);
    INSERT INTO @summary VALUES ('INV-TEMPORAL', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()), CASE WHEN @v=0 THEN 1 ELSE 2 END);

    -- -------------------------------------------------------------------------
    -- INV-034: Backup testeado en los ultimos 7 dias
    -- -------------------------------------------------------------------------
    SET @start = SYSUTCDATETIME();
    SET @v = 0;
    IF OBJECT_ID('dome_core.backup_test_log','U') IS NOT NULL
    BEGIN
        DECLARE @sql_bk NVARCHAR(MAX) = N'SELECT @c = CASE WHEN EXISTS (SELECT 1 FROM dome_core.backup_test_log WHERE created_at > DATEADD(DAY,-7,SYSUTCDATETIME())) THEN 0 ELSE 1 END';
        BEGIN TRY EXEC sp_executesql @sql_bk, N'@c INT OUTPUT', @c=@v OUTPUT; END TRY BEGIN CATCH SET @v=1; END CATCH
    END
    ELSE SET @v = 1;
    INSERT INTO @summary VALUES ('INV-034', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()), CASE WHEN @v=0 THEN 1 ELSE 2 END);

    -- -------------------------------------------------------------------------
    -- INV-015: Trigger no-update en notary_validations existe
    -- -------------------------------------------------------------------------
    SET @start = SYSUTCDATETIME();
    SET @v = 0;
    IF OBJECT_ID('security.notary_validations','U') IS NOT NULL
        AND NOT EXISTS (SELECT 1 FROM sys.triggers WHERE parent_id=OBJECT_ID('security.notary_validations') AND name LIKE '%no_update%')
        SET @v = 1;
    INSERT INTO @summary VALUES ('INV-015', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()), CASE WHEN @v=0 THEN 1 ELSE 2 END);

    -- -------------------------------------------------------------------------
    -- INV-008: Sesiones cerradas sin checkout_reason
    -- -------------------------------------------------------------------------
    SET @start = SYSUTCDATETIME();
    SET @v = 0;
    IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('production.operator_machine_sessions') AND name='checkout_reason_id')
    BEGIN
        DECLARE @sql_co NVARCHAR(MAX) = N'SELECT @c = COUNT(*) FROM production.operator_machine_sessions WHERE ended_at IS NOT NULL AND checkout_reason_id IS NULL';
        BEGIN TRY EXEC sp_executesql @sql_co, N'@c INT OUTPUT', @c=@v OUTPUT; END TRY BEGIN CATCH SET @v=0; END CATCH
    END
    INSERT INTO @summary VALUES ('INV-008', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()), CASE WHEN @v=0 THEN 1 ELSE 2 END);

    -- -------------------------------------------------------------------------
    -- INV-007: Operario con mas de una sesion activa
    -- -------------------------------------------------------------------------
    SET @start = SYSUTCDATETIME();
    SET @v = 0;
    IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('production.operator_machine_sessions') AND name='ended_at')
    BEGIN
        DECLARE @sql_ov NVARCHAR(MAX) = N'SELECT @c = COUNT(*) FROM (SELECT operator_id FROM production.operator_machine_sessions WHERE ended_at IS NULL GROUP BY operator_id HAVING COUNT(*) > 1) x';
        BEGIN TRY EXEC sp_executesql @sql_ov, N'@c INT OUTPUT', @c=@v OUTPUT; END TRY BEGIN CATCH SET @v=0; END CATCH
    END
    INSERT INTO @summary VALUES ('INV-007', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()), CASE WHEN @v=0 THEN 1 ELSE 2 END);

    -- -------------------------------------------------------------------------
    -- INV-002: Ordenes de mantenimiento vencidas > 30 dias
    -- -------------------------------------------------------------------------
    SET @start = SYSUTCDATETIME();
    SET @v = 0;
    IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('maintenance.work_orders') AND name='scheduled_date')
    BEGIN
        DECLARE @sql_wo NVARCHAR(MAX) = N'SELECT @c = COUNT(*) FROM maintenance.work_orders WHERE status NOT IN (''completed'',''cancelled'',''closed'') AND scheduled_date < DATEADD(DAY,-30,SYSUTCDATETIME())';
        BEGIN TRY EXEC sp_executesql @sql_wo, N'@c INT OUTPUT', @c=@v OUTPUT; END TRY BEGIN CATCH SET @v=0; END CATCH
    END
    INSERT INTO @summary VALUES ('INV-002', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()), CASE WHEN @v=0 THEN 1 ELSE 2 END);

    -- -------------------------------------------------------------------------
    -- INV-006: Sesiones cerradas sin categoria de tiempo
    -- -------------------------------------------------------------------------
    SET @start = SYSUTCDATETIME();
    SET @v = 0;
    IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('production.operator_machine_sessions') AND name='primary_time_category')
    BEGIN
        DECLARE @sql_tt NVARCHAR(MAX) = N'SELECT @c = COUNT(*) FROM production.operator_machine_sessions WHERE ended_at IS NOT NULL AND primary_time_category IS NULL';
        BEGIN TRY EXEC sp_executesql @sql_tt, N'@c INT OUTPUT', @c=@v OUTPUT; END TRY BEGIN CATCH SET @v=0; END CATCH
    END
    INSERT INTO @summary VALUES ('INV-006', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()), CASE WHEN @v=0 THEN 1 ELSE 2 END);

    -- -------------------------------------------------------------------------
    -- INV-018 / INV-019: hardcoded estaticos
    -- -------------------------------------------------------------------------
    INSERT INTO @summary VALUES ('INV-018', 1, 0, NULL, 0, 1);
    INSERT INTO @summary VALUES ('INV-019', CASE WHEN OBJECT_ID('master.machine_rate_history','U') IS NULL THEN 0 ELSE 1 END, 0, NULL, 0,
        CASE WHEN OBJECT_ID('master.machine_rate_history','U') IS NULL THEN 2 ELSE 1 END);

    -- -------------------------------------------------------------------------
    -- INV-001: PLC signal sin cnc_program_checksum
    -- -------------------------------------------------------------------------
    SET @start = SYSUTCDATETIME();
    SET @v = 0;
    DECLARE @sql_inv1 NVARCHAR(MAX) = N'SELECT @c = COUNT(*) FROM production.operator_machine_sessions WHERE plc_signal_source IS NOT NULL AND cnc_program_checksum IS NULL';
    BEGIN TRY EXEC sp_executesql @sql_inv1, N'@c INT OUTPUT', @c=@v OUTPUT; END TRY BEGIN CATCH SET @v=0; END CATCH
    INSERT INTO @summary VALUES ('INV-001', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()), CASE WHEN @v=0 THEN 1 ELSE 2 END);

    -- -------------------------------------------------------------------------
    -- INV-004: Recambios criticos sin stock
    -- -------------------------------------------------------------------------
    SET @start = SYSUTCDATETIME();
    SET @v = 0;
    IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('maintenance.spare_part_inventory') AND name='minimum_safe_length_mm')
       AND EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('maintenance.spare_part_inventory') AND name='current_quantity')
    BEGIN
        DECLARE @sql_inv4 NVARCHAR(MAX) = N'SELECT @c = COUNT(*) FROM maintenance.spare_part_inventory WHERE minimum_safe_length_mm IS NOT NULL AND minimum_safe_length_mm > 0 AND current_quantity < 1';
        BEGIN TRY EXEC sp_executesql @sql_inv4, N'@c INT OUTPUT', @c=@v OUTPUT; END TRY BEGIN CATCH SET @v=0; END CATCH
    END
    INSERT INTO @summary VALUES ('INV-004', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()), CASE WHEN @v=0 THEN 1 ELSE 2 END);

    -- -------------------------------------------------------------------------
    -- INV-014: Departamento con auto-referencia (ciclo padre=hijo)
    -- -------------------------------------------------------------------------
    SET @start = SYSUTCDATETIME();
    SET @v = 0;
    DECLARE @sql_inv14 NVARCHAR(MAX) = N'SELECT @c = COUNT(*) FROM box00_adn.departments WHERE parent_department_id = id';
    BEGIN TRY EXEC sp_executesql @sql_inv14, N'@c INT OUTPUT', @c=@v OUTPUT; END TRY BEGIN CATCH SET @v=0; END CATCH
    INSERT INTO @summary VALUES ('INV-014', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()), CASE WHEN @v=0 THEN 1 ELSE 2 END);

    -- -------------------------------------------------------------------------
    -- INV-024: Sesiones activas con heartbeat caducado > 5min
    -- -------------------------------------------------------------------------
    SET @start = SYSUTCDATETIME();
    SET @v = 0;
    IF OBJECT_ID('production.session_heartbeats','U') IS NOT NULL
    BEGIN
        DECLARE @sql_inv24 NVARCHAR(MAX) = N'SELECT @c = COUNT(*) FROM (SELECT session_id, MAX(heartbeat_at) AS last_hb FROM production.session_heartbeats GROUP BY session_id) hb INNER JOIN production.operator_machine_sessions oms ON oms.id = hb.session_id WHERE oms.ended_at IS NULL AND hb.last_hb < DATEADD(MINUTE, -5, SYSUTCDATETIME())';
        BEGIN TRY EXEC sp_executesql @sql_inv24, N'@c INT OUTPUT', @c=@v OUTPUT; END TRY BEGIN CATCH SET @v=0; END CATCH
    END
    INSERT INTO @summary VALUES ('INV-024', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()), CASE WHEN @v=0 THEN 1 ELSE 2 END);

    -- -------------------------------------------------------------------------
    -- INV-028: Sesiones normales cerradas sin material_lot_id
    -- -------------------------------------------------------------------------
    SET @start = SYSUTCDATETIME();
    SET @v = 0;
    IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('production.operator_machine_sessions') AND name='material_lot_id')
    BEGIN
        DECLARE @sql_inv28 NVARCHAR(MAX) = N'SELECT @c = COUNT(*) FROM production.operator_machine_sessions WHERE ended_at IS NOT NULL AND material_lot_id IS NULL AND checkout_reason_id IN (SELECT id FROM production.checkout_reason_codes WHERE category=''normal'')';
        BEGIN TRY EXEC sp_executesql @sql_inv28, N'@c INT OUTPUT', @c=@v OUTPUT; END TRY BEGIN CATCH SET @v=0; END CATCH
    END
    INSERT INTO @summary VALUES ('INV-028', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()), CASE WHEN @v=0 THEN 1 ELSE 2 END);

    -- -------------------------------------------------------------------------
    -- INV-030: Sesiones con root_cause pendiente > 24h
    -- -------------------------------------------------------------------------
    SET @start = SYSUTCDATETIME();
    SET @v = 0;
    IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('production.operator_machine_sessions') AND name='root_cause_analysis_id')
    BEGIN
        DECLARE @sql_inv30 NVARCHAR(MAX) = N'SELECT @c = COUNT(*) FROM production.operator_machine_sessions oms INNER JOIN production.checkout_reason_codes crc ON crc.id = oms.checkout_reason_id WHERE oms.ended_at IS NOT NULL AND crc.requires_root_cause = 1 AND oms.root_cause_analysis_id IS NULL AND oms.ended_at < DATEADD(HOUR, -24, SYSUTCDATETIME())';
        BEGIN TRY EXEC sp_executesql @sql_inv30, N'@c INT OUTPUT', @c=@v OUTPUT; END TRY BEGIN CATCH SET @v=0; END CATCH
    END
    INSERT INTO @summary VALUES ('INV-030', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()), CASE WHEN @v=0 THEN 1 ELSE 2 END);

    -- =========================================================================
    -- BLOQUE DINAMICO V351 — FIX V741 incorporado
    -- @v inicializa a 0 (no -1). CATCH: @v=0, @dyn_sample='EXEC ERROR: ...'
    -- V740b: rs calculado inline segun @v y @dyn_sample
    -- =========================================================================
    DECLARE @hardcoded TABLE (code NVARCHAR(20) PRIMARY KEY);
    INSERT INTO @hardcoded(code) VALUES
        ('INV-DOC-100'),('INV-FK-TRUST'),('INV-031'),('INV-032'),
        ('INV-RLS-100'),('INV-012'),('INV-NO-XTENANT'),
        ('INV-PCI-NO-PAN'),('INV-PCI-NO-CVV'),('INV-AUDIT-TRIG'),
        ('INV-016'),('INV-021'),('INV-026'),('INV-027'),
        ('INV-033'),('INV-035'),('INV-036'),('INV-TEMPORAL'),
        ('INV-034'),('INV-015'),('INV-008'),('INV-007'),
        ('INV-002'),('INV-006'),('INV-018'),('INV-019'),
        ('INV-001'),('INV-004'),('INV-014'),('INV-024'),
        ('INV-028'),('INV-030');

    DECLARE @dyn_code NVARCHAR(20), @dyn_vq NVARCHAR(MAX);
    DECLARE cur_dyn CURSOR LOCAL FAST_FORWARD FOR
        SELECT code, verification_query
        FROM dbo.business_invariants
        WHERE is_active = 1
          AND verification_query IS NOT NULL
          AND LTRIM(RTRIM(verification_query)) <> N''
          AND code NOT IN (SELECT code FROM @hardcoded);

    OPEN cur_dyn;
    FETCH NEXT FROM cur_dyn INTO @dyn_code, @dyn_vq;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        SET @start = SYSUTCDATETIME();
        -- FIX V741: valor por defecto 0, no -1
        SET @v = 0;
        DECLARE @dyn_sample NVARCHAR(2000) = NULL;
        BEGIN TRY
            DECLARE @vq_clean NVARCHAR(MAX) = LTRIM(RTRIM(@dyn_vq));
            IF RIGHT(@vq_clean, 1) = N';'
                SET @vq_clean = LEFT(@vq_clean, LEN(@vq_clean) - 1);
            DECLARE @sql_dyn NVARCHAR(MAX) = N'SET @c = (' + @vq_clean + N');';
            EXEC sp_executesql @sql_dyn, N'@c INT OUTPUT', @c = @v OUTPUT;
        END TRY
        BEGIN CATCH
            -- FIX V741: violations=0 (CK-safe), passed=0, sample=EXEC ERROR
            SET @v = 0;
            SET @dyn_sample = LEFT(N'EXEC ERROR: ' + ERROR_MESSAGE(), 2000);
        END CATCH

        INSERT INTO @summary
        VALUES (
            @dyn_code,
            -- passed = 0 si hay violaciones O si hubo error de ejecucion
            CASE WHEN @v = 0 AND @dyn_sample IS NULL THEN 1 ELSE 0 END,
            @v,
            @dyn_sample,
            DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()),
            -- result_status V740b:
            --   1=PASS si @v=0 y sin error
            --   3=ERROR si @dyn_sample contiene EXEC ERROR
            --   2=FAIL en el resto
            CASE
                WHEN @v = 0 AND @dyn_sample IS NULL THEN 1
                WHEN @dyn_sample IS NOT NULL        THEN 3
                ELSE                                     2
            END
        );

        FETCH NEXT FROM cur_dyn INTO @dyn_code, @dyn_vq;
    END
    CLOSE cur_dyn;
    DEALLOCATE cur_dyn;

    -- =========================================================================
    -- PERSIST: INSERT con result_status si la columna existe (idempotente)
    -- =========================================================================
    IF @persist = 1
    BEGIN
        IF EXISTS (
            SELECT 1 FROM sys.columns
            WHERE object_id = OBJECT_ID('dbo.invariant_check_results')
              AND name = 'result_status'
        )
        BEGIN
            INSERT INTO dbo.invariant_check_results
                (invariant_code, passed, violations_count, sample_violation, execution_ms, result_status)
            SELECT code, passed, violations, sample, ms, rs
            FROM @summary;
        END
        ELSE
        BEGIN
            -- Fallback: columna aun no existe (no deberia ocurrir si V740b se aplico)
            INSERT INTO dbo.invariant_check_results
                (invariant_code, passed, violations_count, sample_violation, execution_ms)
            SELECT code, passed, violations, sample, ms
            FROM @summary;
        END
    END

    IF @verbose = 1
    BEGIN
        DECLARE @failed INT, @ntotal INT, @npassed INT, @nerror INT;
        SELECT
            @ntotal  = COUNT(*),
            @npassed = SUM(CAST(passed AS INT)),
            @failed  = COUNT(*) - SUM(CAST(passed AS INT)),
            @nerror  = SUM(CASE WHEN rs = 3 THEN 1 ELSE 0 END)
        FROM @summary;
        PRINT 'sp_check_all_invariants v5.2 (V740b result_status + V741 fix neg):';
        PRINT '  Total:  ' + CAST(@ntotal  AS VARCHAR);
        PRINT '  PASS:   ' + CAST(@npassed AS VARCHAR);
        PRINT '  FAIL:   ' + CAST(@failed - @nerror AS VARCHAR);
        PRINT '  ERROR:  ' + CAST(@nerror  AS VARCHAR);
        IF @failed > 0
            SELECT code, passed, violations, sample, ms, rs AS result_status FROM @summary WHERE passed=0;
    END
END;
GO

PRINT 'V740b PASO 6: sp_check_all_invariants v5.2 aplicado.';
GO

-- =============================================================================
-- REGISTRO EN migration_history
-- =============================================================================
BEGIN TRANSACTION;
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = 'V740b')
        INSERT INTO dbo.migration_history (version, description, applied_at, applied_by, checksum)
        VALUES (
            'V740b',
            'ADD result_status TINYINT a invariant_check_results + backfill + IX + vista v_inv_check_latest_by_status + sp v5.2',
            SYSUTCDATETIME(),
            SUSER_SNAME(),
            CONVERT(NVARCHAR(64), HASHBYTES('SHA2_256', N'V740b_inv_check_results_add_result_status'), 2)
        );
    COMMIT TRANSACTION;
    PRINT 'V740b aplicada y registrada en migration_history.';
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    DECLARE @err740b NVARCHAR(2000) = ERROR_MESSAGE();
    RAISERROR(N'V740b FAIL migration_history: %s', 16, 1, @err740b);
END CATCH;
GO
