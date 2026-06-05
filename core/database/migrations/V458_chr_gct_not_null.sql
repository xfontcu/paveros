-- =============================================================================
-- V458 — ALTER COLUMN NOT NULL: chr_snapshots / gct_costes_directos / gct_gastos_indirectos
-- =============================================================================
-- CONTEXTO:
--   V450c falló con "uno o más objetos tienen acceso a columna" porque las security
--   policies sp_rls_rrhh_chr_snapshots / sp_rls_rrhh_gct_costes_directos /
--   sp_rls_rrhh_gct_gastos_indirectos tienen WITH SCHEMABINDING ON.
--
--   INVESTIGACIÓN PRE-FLIGHT (2026-05-24):
--   - Las 3 policies están en schema DBO (no rrhh como su nombre sugiere).
--     V450c y primera versión V458 usaban DROP ... rrhh.sp_rls_... → drop silencioso.
--   - Triggers en las tablas: is_schema_bound=0 → no bloquean.
--   - Vistas dependientes (v_cet_por_empleado, v_chr_by_department, v_gct_precio_hora):
--     is_schema_bound=0 → no bloquean.
--   - CHECK constraints chr_snapshots: ninguna referencia company_id → no bloquean.
--   - FKs: FK_chr_snapshots_company_id → companies → no bloquea ALTER NULL→NOT NULL.
--
--   V450 F4 ya backfilló company_id = Pàver UUID en TODAS las rows (0 NULLs).
--
-- ESTRATEGIA:
--   DROP SECURITY POLICY dbo.<policy> (schema correcto = dbo)
--   ALTER TABLE rrhh.<tabla> ALTER COLUMN company_id UNIQUEIDENTIFIER NOT NULL
--   CREATE SECURITY POLICY dbo.<policy> (...) WITH (STATE=ON, SCHEMABINDING=ON)
--
--   NOTA TRANSACCIONAL: En SQL Server, DROP SECURITY POLICY + ALTER COLUMN + CREATE
--   SECURITY POLICY se ejecutan como DDL en transacción implícita por bloque GO.
--   Usamos TRY/CATCH con XACT_ABORT para que el bloque sea atómico, pero SIN
--   BEGIN TRANSACTION explícita envolvente para el DROP (evitar ROLLBACK silencioso).
--   Cada tabla tiene su propio bloque GO independiente.
--
-- PRE-FLIGHT (capturado 2026-05-24):
--   chr_snapshots:         3 rows, 0 NULLs
--   gct_costes_directos:  20 rows, 0 NULLs
--   gct_gastos_indirectos: 6 rows, 0 NULLs
--   RLS baseline: 421 FILTER + 1678 BLOCK = 2099 total
--   Invariantes baseline: 133 total (126 PASS / 7 FAIL)
--
-- IDEMPOTENCIA: si column YA es NOT NULL → skip ALTER
-- ATOMICIDAD: cada tabla en bloque independiente con TRY/CATCH
--
-- Autor: SONNET-V458  |  Fecha: 2026-05-24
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

PRINT '=== V458 START: chr/gct ALTER COLUMN NOT NULL (drop+recreate RLS, schema=dbo) ===';
PRINT CONVERT(VARCHAR, GETDATE(), 121);
GO

-- =============================================================================
-- TABLA 1: rrhh.chr_snapshots
-- Security policy: dbo.sp_rls_rrhh_chr_snapshots
-- =============================================================================
BEGIN TRY

    -- Verificación pre-condición: 0 NULLs obligatorio
    DECLARE @nulls_chr INT;
    SELECT @nulls_chr = COUNT(*) FROM rrhh.chr_snapshots WHERE company_id IS NULL;
    IF @nulls_chr > 0
        THROW 70001, 'V458-CHR: company_id tiene NULLs — backfill incompleto', 1;

    -- Verificación idempotencia
    IF EXISTS (
        SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
        WHERE TABLE_SCHEMA='rrhh' AND TABLE_NAME='chr_snapshots'
          AND COLUMN_NAME='company_id' AND IS_NULLABLE='NO'
    )
    BEGIN
        PRINT '[chr_snapshots] company_id YA es NOT NULL — skip (idempotente)';
    END
    ELSE
    BEGIN
        PRINT '[chr_snapshots] PASO 1: DROP dbo.sp_rls_rrhh_chr_snapshots';
        DROP SECURITY POLICY IF EXISTS dbo.sp_rls_rrhh_chr_snapshots;

        PRINT '[chr_snapshots] PASO 2: ALTER COLUMN NOT NULL';
        ALTER TABLE rrhh.chr_snapshots
            ALTER COLUMN company_id UNIQUEIDENTIFIER NOT NULL;

        PRINT '[chr_snapshots] PASO 3: CREATE SECURITY POLICY (dbo, FILTER + 4 BLOCK)';
        CREATE SECURITY POLICY dbo.sp_rls_rrhh_chr_snapshots
            ADD FILTER PREDICATE dbo.fn_rls_filter_by_company_guid(company_id)
                ON rrhh.chr_snapshots,
            ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id)
                ON rrhh.chr_snapshots AFTER INSERT,
            ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id)
                ON rrhh.chr_snapshots AFTER UPDATE,
            ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id)
                ON rrhh.chr_snapshots BEFORE UPDATE,
            ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id)
                ON rrhh.chr_snapshots BEFORE DELETE
        WITH (STATE = ON, SCHEMABINDING = ON);

        -- Verificación post: 5 predicates + is_enabled=1
        DECLARE @pred_chr INT;
        SELECT @pred_chr = COUNT(*)
        FROM sys.security_policies sp
        JOIN sys.security_predicates spp ON sp.object_id = spp.object_id
        WHERE sp.name = 'sp_rls_rrhh_chr_snapshots'
          AND SCHEMA_NAME(sp.schema_id) = 'dbo'
          AND sp.is_enabled = 1
          AND OBJECT_NAME(spp.target_object_id) = 'chr_snapshots';

        IF @pred_chr <> 5
            THROW 70002, 'V458-CHR: Policy recreada con predicates incorrectos (esperado=5)', 1;

        PRINT '[chr_snapshots] OK — NOT NULL + 5 predicates RLS restaurados';
    END

END TRY
BEGIN CATCH
    DECLARE @msg_chr NVARCHAR(2048) = ERROR_MESSAGE();
    PRINT '[chr_snapshots] ERROR: ' + @msg_chr;
    -- Si la policy fue dropeada pero el ALTER falló, recrearla como nullable (safety net)
    IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_rrhh_chr_snapshots' AND SCHEMA_NAME(schema_id)='dbo')
    BEGIN
        PRINT '[chr_snapshots] SAFETY NET: recreando policy sin cambio de nullability';
        BEGIN TRY
            CREATE SECURITY POLICY dbo.sp_rls_rrhh_chr_snapshots
                ADD FILTER PREDICATE dbo.fn_rls_filter_by_company_guid(company_id)
                    ON rrhh.chr_snapshots,
                ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id)
                    ON rrhh.chr_snapshots AFTER INSERT,
                ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id)
                    ON rrhh.chr_snapshots AFTER UPDATE,
                ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id)
                    ON rrhh.chr_snapshots BEFORE UPDATE,
                ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id)
                    ON rrhh.chr_snapshots BEFORE DELETE
            WITH (STATE = ON, SCHEMABINDING = ON);
            PRINT '[chr_snapshots] SAFETY NET OK — policy restaurada';
        END TRY
        BEGIN CATCH
            PRINT '[chr_snapshots] SAFETY NET FAILED: ' + ERROR_MESSAGE();
        END CATCH;
    END
    RAISERROR('[chr_snapshots] FAILED — ver mensaje arriba', 16, 1);
END CATCH;
GO

-- =============================================================================
-- TABLA 2: rrhh.gct_costes_directos
-- Security policy: dbo.sp_rls_rrhh_gct_costes_directos
-- =============================================================================
BEGIN TRY

    DECLARE @nulls_gct INT;
    SELECT @nulls_gct = COUNT(*) FROM rrhh.gct_costes_directos WHERE company_id IS NULL;
    IF @nulls_gct > 0
        THROW 70003, 'V458-GCT-DIR: company_id tiene NULLs — backfill incompleto', 1;

    IF EXISTS (
        SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
        WHERE TABLE_SCHEMA='rrhh' AND TABLE_NAME='gct_costes_directos'
          AND COLUMN_NAME='company_id' AND IS_NULLABLE='NO'
    )
    BEGIN
        PRINT '[gct_costes_directos] company_id YA es NOT NULL — skip (idempotente)';
    END
    ELSE
    BEGIN
        PRINT '[gct_costes_directos] PASO 1: DROP dbo.sp_rls_rrhh_gct_costes_directos';
        DROP SECURITY POLICY IF EXISTS dbo.sp_rls_rrhh_gct_costes_directos;

        PRINT '[gct_costes_directos] PASO 2: ALTER COLUMN NOT NULL';
        ALTER TABLE rrhh.gct_costes_directos
            ALTER COLUMN company_id UNIQUEIDENTIFIER NOT NULL;

        PRINT '[gct_costes_directos] PASO 3: CREATE SECURITY POLICY (dbo, FILTER + 4 BLOCK)';
        CREATE SECURITY POLICY dbo.sp_rls_rrhh_gct_costes_directos
            ADD FILTER PREDICATE dbo.fn_rls_filter_by_company_guid(company_id)
                ON rrhh.gct_costes_directos,
            ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id)
                ON rrhh.gct_costes_directos AFTER INSERT,
            ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id)
                ON rrhh.gct_costes_directos AFTER UPDATE,
            ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id)
                ON rrhh.gct_costes_directos BEFORE UPDATE,
            ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id)
                ON rrhh.gct_costes_directos BEFORE DELETE
        WITH (STATE = ON, SCHEMABINDING = ON);

        DECLARE @pred_gct INT;
        SELECT @pred_gct = COUNT(*)
        FROM sys.security_policies sp
        JOIN sys.security_predicates spp ON sp.object_id = spp.object_id
        WHERE sp.name = 'sp_rls_rrhh_gct_costes_directos'
          AND SCHEMA_NAME(sp.schema_id) = 'dbo'
          AND sp.is_enabled = 1
          AND OBJECT_NAME(spp.target_object_id) = 'gct_costes_directos';

        IF @pred_gct <> 5
            THROW 70004, 'V458-GCT-DIR: Policy recreada con predicates incorrectos (esperado=5)', 1;

        PRINT '[gct_costes_directos] OK — NOT NULL + 5 predicates RLS restaurados';
    END

END TRY
BEGIN CATCH
    DECLARE @msg_gct NVARCHAR(2048) = ERROR_MESSAGE();
    PRINT '[gct_costes_directos] ERROR: ' + @msg_gct;
    IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_rrhh_gct_costes_directos' AND SCHEMA_NAME(schema_id)='dbo')
    BEGIN
        PRINT '[gct_costes_directos] SAFETY NET: recreando policy';
        BEGIN TRY
            CREATE SECURITY POLICY dbo.sp_rls_rrhh_gct_costes_directos
                ADD FILTER PREDICATE dbo.fn_rls_filter_by_company_guid(company_id)
                    ON rrhh.gct_costes_directos,
                ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id)
                    ON rrhh.gct_costes_directos AFTER INSERT,
                ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id)
                    ON rrhh.gct_costes_directos AFTER UPDATE,
                ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id)
                    ON rrhh.gct_costes_directos BEFORE UPDATE,
                ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id)
                    ON rrhh.gct_costes_directos BEFORE DELETE
            WITH (STATE = ON, SCHEMABINDING = ON);
            PRINT '[gct_costes_directos] SAFETY NET OK';
        END TRY
        BEGIN CATCH
            PRINT '[gct_costes_directos] SAFETY NET FAILED: ' + ERROR_MESSAGE();
        END CATCH;
    END
    RAISERROR('[gct_costes_directos] FAILED — ver mensaje arriba', 16, 1);
END CATCH;
GO

-- =============================================================================
-- TABLA 3: rrhh.gct_gastos_indirectos
-- Security policy: dbo.sp_rls_rrhh_gct_gastos_indirectos
-- =============================================================================
BEGIN TRY

    DECLARE @nulls_ind INT;
    SELECT @nulls_ind = COUNT(*) FROM rrhh.gct_gastos_indirectos WHERE company_id IS NULL;
    IF @nulls_ind > 0
        THROW 70005, 'V458-GCT-IND: company_id tiene NULLs — backfill incompleto', 1;

    IF EXISTS (
        SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
        WHERE TABLE_SCHEMA='rrhh' AND TABLE_NAME='gct_gastos_indirectos'
          AND COLUMN_NAME='company_id' AND IS_NULLABLE='NO'
    )
    BEGIN
        PRINT '[gct_gastos_indirectos] company_id YA es NOT NULL — skip (idempotente)';
    END
    ELSE
    BEGIN
        PRINT '[gct_gastos_indirectos] PASO 1: DROP dbo.sp_rls_rrhh_gct_gastos_indirectos';
        DROP SECURITY POLICY IF EXISTS dbo.sp_rls_rrhh_gct_gastos_indirectos;

        PRINT '[gct_gastos_indirectos] PASO 2: ALTER COLUMN NOT NULL';
        ALTER TABLE rrhh.gct_gastos_indirectos
            ALTER COLUMN company_id UNIQUEIDENTIFIER NOT NULL;

        PRINT '[gct_gastos_indirectos] PASO 3: CREATE SECURITY POLICY (dbo, FILTER + 4 BLOCK)';
        CREATE SECURITY POLICY dbo.sp_rls_rrhh_gct_gastos_indirectos
            ADD FILTER PREDICATE dbo.fn_rls_filter_by_company_guid(company_id)
                ON rrhh.gct_gastos_indirectos,
            ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id)
                ON rrhh.gct_gastos_indirectos AFTER INSERT,
            ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id)
                ON rrhh.gct_gastos_indirectos AFTER UPDATE,
            ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id)
                ON rrhh.gct_gastos_indirectos BEFORE UPDATE,
            ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id)
                ON rrhh.gct_gastos_indirectos BEFORE DELETE
        WITH (STATE = ON, SCHEMABINDING = ON);

        DECLARE @pred_ind INT;
        SELECT @pred_ind = COUNT(*)
        FROM sys.security_policies sp
        JOIN sys.security_predicates spp ON sp.object_id = spp.object_id
        WHERE sp.name = 'sp_rls_rrhh_gct_gastos_indirectos'
          AND SCHEMA_NAME(sp.schema_id) = 'dbo'
          AND sp.is_enabled = 1
          AND OBJECT_NAME(spp.target_object_id) = 'gct_gastos_indirectos';

        IF @pred_ind <> 5
            THROW 70006, 'V458-GCT-IND: Policy recreada con predicates incorrectos (esperado=5)', 1;

        PRINT '[gct_gastos_indirectos] OK — NOT NULL + 5 predicates RLS restaurados';
    END

END TRY
BEGIN CATCH
    DECLARE @msg_ind NVARCHAR(2048) = ERROR_MESSAGE();
    PRINT '[gct_gastos_indirectos] ERROR: ' + @msg_ind;
    IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_rrhh_gct_gastos_indirectos' AND SCHEMA_NAME(schema_id)='dbo')
    BEGIN
        PRINT '[gct_gastos_indirectos] SAFETY NET: recreando policy';
        BEGIN TRY
            CREATE SECURITY POLICY dbo.sp_rls_rrhh_gct_gastos_indirectos
                ADD FILTER PREDICATE dbo.fn_rls_filter_by_company_guid(company_id)
                    ON rrhh.gct_gastos_indirectos,
                ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id)
                    ON rrhh.gct_gastos_indirectos AFTER INSERT,
                ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id)
                    ON rrhh.gct_gastos_indirectos AFTER UPDATE,
                ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id)
                    ON rrhh.gct_gastos_indirectos BEFORE UPDATE,
                ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id)
                    ON rrhh.gct_gastos_indirectos BEFORE DELETE
            WITH (STATE = ON, SCHEMABINDING = ON);
            PRINT '[gct_gastos_indirectos] SAFETY NET OK';
        END TRY
        BEGIN CATCH
            PRINT '[gct_gastos_indirectos] SAFETY NET FAILED: ' + ERROR_MESSAGE();
        END CATCH;
    END
    RAISERROR('[gct_gastos_indirectos] FAILED — ver mensaje arriba', 16, 1);
END CATCH;
GO

-- =============================================================================
-- MIGRATION_HISTORY + VERIFICACIÓN FINAL
-- =============================================================================
BEGIN TRY
    BEGIN TRANSACTION;

    -- Verificar las 3 tablas son NOT NULL
    DECLARE @ok_count INT = 0;
    SELECT @ok_count = COUNT(*)
    FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA='rrhh'
      AND TABLE_NAME IN ('chr_snapshots','gct_costes_directos','gct_gastos_indirectos')
      AND COLUMN_NAME='company_id'
      AND IS_NULLABLE='NO';

    IF @ok_count <> 3
        THROW 70007, 'V458-FINAL: No todas las tablas quedaron NOT NULL. Revisar logs.', 1;

    -- Verificar 15 predicates totales restaurados
    DECLARE @total_pred INT = 0;
    SELECT @total_pred = COUNT(*)
    FROM sys.security_policies sp
    JOIN sys.security_predicates spp ON sp.object_id = spp.object_id
    WHERE sp.name IN ('sp_rls_rrhh_chr_snapshots','sp_rls_rrhh_gct_costes_directos','sp_rls_rrhh_gct_gastos_indirectos')
      AND SCHEMA_NAME(sp.schema_id) = 'dbo'
      AND sp.is_enabled = 1;

    IF @total_pred <> 15
        THROW 70008,
            'V458-FINAL: Predicates RLS incorrectos. Esperado=15, Obtenido=' + CAST(@total_pred AS NVARCHAR(10)),
            1;

    -- 0 NULLs residuales
    DECLARE @total_nulls INT = 0;
    SELECT @total_nulls =
        (SELECT COUNT(*) FROM rrhh.chr_snapshots WHERE company_id IS NULL) +
        (SELECT COUNT(*) FROM rrhh.gct_costes_directos WHERE company_id IS NULL) +
        (SELECT COUNT(*) FROM rrhh.gct_gastos_indirectos WHERE company_id IS NULL);

    IF @total_nulls > 0
        THROW 70009, 'V458-FINAL: NULLs residuales detectados post-ALTER', 1;

    -- Registrar en migration_history (idempotente)
    IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='458')
    BEGIN
        INSERT INTO dbo.migration_history
            (version, script_name, checksum, applied_by, applied_at, success, error_message,
             created_at, created_by, modified_at, modified_by)
        VALUES
            ('458', 'V458_chr_gct_not_null.sql', 'sha256:pending',
             ORIGINAL_LOGIN(), GETDATE(), 1, NULL,
             GETDATE(), ORIGINAL_LOGIN(), GETDATE(), ORIGINAL_LOGIN());
        PRINT 'V458 registrada en migration_history';
    END
    ELSE
        PRINT 'V458 ya en migration_history (idempotente)';

    COMMIT TRANSACTION;

    PRINT '';
    PRINT '=== V458 COMPLETE ===';
    PRINT '  3 tablas company_id NOT NULL';
    PRINT '  15 predicates RLS restaurados (3 x FILTER + 3 x 4 BLOCK)';
    PRINT '  0 NULLs residuales';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    DECLARE @msg_fin NVARCHAR(2048) = ERROR_MESSAGE();
    PRINT 'V458-FINAL ERROR: ' + @msg_fin;
    THROW;
END CATCH;
GO

PRINT '=== V458 END ===';
PRINT CONVERT(VARCHAR, GETDATE(), 121);
GO
