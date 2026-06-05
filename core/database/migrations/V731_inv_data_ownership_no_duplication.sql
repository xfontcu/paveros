-- =============================================================================
--  V731 - INV-DATA-OWNERSHIP-NO-DUPLICATION
--         Pilar 4 DRY Ownership - invariante nightly + backfill datos
--
--  Contenido:
--    A) Tabla ai.data_ownership_violations_history (registro historico)
--    B) SP dbo.sp_check_inv_data_ownership_no_duplication (6 checks)
--    C) INSERT en dbo.business_invariants (registro formal invariante)
--    D) Backfill datos divergidos REALES ya confirmados:
--       - quality.customer_satisfaction: 2/8 filas customer_name divergente
--         -> UPDATE SET customer_name = engineering.customers.customer_name
--       - quality.ppap_submissions: 12/12 filas divergentes (seeds)
--         -> UPDATE SET customer_name = engineering.customers, product_name = engineering.products
--    E) Primera ejecucion del invariante post-backfill (PASS esperado)
--
--  6 checks (spec del audit Pilar4):
--    CHECK 1: customer_name divergidos en quality.customer_satisfaction
--    CHECK 2: customer_name divergidos en quality.ppap_submissions (no-demo)
--    CHECK 3: supplier_name divergidos en procurement.subcontract_orders
--    CHECK 4: master.suppliers score columns sin trigger sync desde procurement
--    CHECK 5: supply.supplier_materials sin FK a master.materials
--    CHECK 6: objetos T-SQL con INSERT cross-schema no autorizado
--
--  Pitfalls T-SQL aplicados (feedback_sql_server_redaccion_scripts_pitfalls):
--    - sp_executesql N'...' en UNA SOLA LINEA para CREATE TABLE/SP
--    - NO RETURN fuera SP
--    - NO GO dentro TRY/CATCH
--    - @apply BIT = 0 DRY-RUN por defecto
--    - BEGIN TRAN/COMMIT por bloque atomico
--    - ASCII puro (sin tildes ni n con virg)
--    - Backfill con TRY/CATCH individual por tabla
--
--  Author: Sonnet (Pilar 4 DRY Ownership sprint 2026-06-04)
--  Date: 2026-06-04
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

USE PaverBD;
GO

PRINT '-- V731 INV-DATA-OWNERSHIP-NO-DUPLICATION (Pilar 4 DRY Ownership) ------';
DECLARE @apply BIT = 0;
DECLARE @dry NVARCHAR(20) = CASE WHEN @apply = 0 THEN 'DRY-RUN' ELSE 'APPLY REAL' END;
PRINT '   Modo: ' + @dry;

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '731' AND success = 1)
BEGIN
    PRINT '   [SKIP] V731 ya aplicada.';
END
ELSE IF @apply = 0
BEGIN
    PRINT '   [DRY-RUN] Si @apply=1:';
    PRINT '      A) CREATE TABLE ai.data_ownership_violations_history';
    PRINT '      B) CREATE PROCEDURE dbo.sp_check_inv_data_ownership_no_duplication (6 checks)';
    PRINT '      C) INSERT dbo.business_invariants INV-DATA-OWNERSHIP-NO-DUPLICATION';
    PRINT '      D) Backfill quality.customer_satisfaction (2 filas divergentes esperadas)';
    PRINT '      D) Backfill quality.ppap_submissions customer_name+product_name (12 filas seeds)';
    PRINT '      E) Primera ejecucion invariante post-backfill';
    PRINT '';

    -- Pre-validaciones DRY-RUN: contar filas divergidas para confirmar audit
    DECLARE @v_cs_mismatch INT = 0;
    DECLARE @v_ppap_mismatch INT = 0;
    DECLARE @v_cs_col BIT = 0;
    DECLARE @v_ppap_cust_col BIT = 0;
    DECLARE @v_ppap_prod_col BIT = 0;

    IF EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA='quality' AND TABLE_NAME='customer_satisfaction' AND COLUMN_NAME='customer_name')
        SET @v_cs_col = 1;
    IF EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA='quality' AND TABLE_NAME='ppap_submissions' AND COLUMN_NAME='customer_name')
        SET @v_ppap_cust_col = 1;
    IF EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA='quality' AND TABLE_NAME='ppap_submissions' AND COLUMN_NAME='product_name')
        SET @v_ppap_prod_col = 1;

    PRINT '   [DRY-RUN] quality.customer_satisfaction.customer_name existe: ' + CAST(@v_cs_col AS NVARCHAR);
    PRINT '   [DRY-RUN] quality.ppap_submissions.customer_name existe: ' + CAST(@v_ppap_cust_col AS NVARCHAR);
    PRINT '   [DRY-RUN] quality.ppap_submissions.product_name existe: ' + CAST(@v_ppap_prod_col AS NVARCHAR);

    IF @v_cs_col = 1
    BEGIN
        SELECT @v_cs_mismatch = COUNT(*)
        FROM quality.customer_satisfaction cs
        JOIN engineering.customers ec ON cs.customer_id = ec.id
        WHERE cs.customer_name IS NOT NULL AND cs.customer_name != ec.customer_name;
        PRINT '   [DRY-RUN] quality.customer_satisfaction filas divergentes: ' + CAST(@v_cs_mismatch AS NVARCHAR);
    END

    IF @v_ppap_cust_col = 1
    BEGIN
        SELECT @v_ppap_mismatch = COUNT(*)
        FROM quality.ppap_submissions ps
        JOIN engineering.customers ec ON ps.customer_id = ec.id
        WHERE ps.customer_name IS NOT NULL AND ps.customer_name != ec.customer_name;
        PRINT '   [DRY-RUN] quality.ppap_submissions filas con customer_name divergente: ' + CAST(@v_ppap_mismatch AS NVARCHAR);
    END

    PRINT '   [DRY-RUN] Backfill estimado: ' + CAST(@v_cs_mismatch + @v_ppap_mismatch AS NVARCHAR) + ' filas actualizadas si @apply=1';
END
ELSE
BEGIN
    -- Contador total filas backfill para el resumen final
    DECLARE @total_backfill INT = 0;
    DECLARE @rows_affected INT = 0;

    BEGIN TRY
        -- =================================================================
        -- A) CREATE TABLE ai.data_ownership_violations_history
        -- =================================================================
        IF OBJECT_ID('ai.data_ownership_violations_history', 'U') IS NULL
        BEGIN
            EXEC sp_executesql N'CREATE TABLE ai.data_ownership_violations_history ( id BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_dov_hist PRIMARY KEY, checked_at DATETIME2(3) NOT NULL CONSTRAINT DF_dov_checked DEFAULT SYSUTCDATETIME(), check_name NVARCHAR(100) NOT NULL, schema_table NVARCHAR(200) NOT NULL, violations_count INT NOT NULL CONSTRAINT DF_dov_count DEFAULT 0, sample_violation NVARCHAR(2000) NULL, status NVARCHAR(20) NOT NULL CONSTRAINT DF_dov_status DEFAULT N''PASS'' CONSTRAINT CK_dov_status CHECK (status IN (N''PASS'', N''FAIL'', N''WARN'')), auto_fixed INT NOT NULL CONSTRAINT DF_dov_fixed DEFAULT 0, notes NVARCHAR(500) NULL, created_at DATETIME2(3) NOT NULL CONSTRAINT DF_dov_created_at DEFAULT SYSUTCDATETIME(), created_by NVARCHAR(128) NOT NULL CONSTRAINT DF_dov_created_by DEFAULT SUSER_SNAME(), modified_at DATETIME2(3) NOT NULL CONSTRAINT DF_dov_modified_at DEFAULT SYSUTCDATETIME(), modified_by NVARCHAR(128) NOT NULL CONSTRAINT DF_dov_modified_by DEFAULT SUSER_SNAME() );';
            EXEC sp_executesql N'CREATE NONCLUSTERED INDEX IX_dov_checked ON ai.data_ownership_violations_history (checked_at DESC) INCLUDE (check_name, status, violations_count);';
            EXEC sys.sp_addextendedproperty @name = N'MS_Description', @value = N'V731 Pilar4 DRY Ownership: historial de ejecuciones del invariante INV-DATA-OWNERSHIP-NO-DUPLICATION. Cada fila = una ejecucion de uno de los 6 checks. Permite trend analysis y alertas nightly por ai worker.', @level0type = N'SCHEMA', @level0name = N'ai', @level1type = N'TABLE', @level1name = N'data_ownership_violations_history';
            PRINT '   [OK] CREATE TABLE ai.data_ownership_violations_history';
        END
        ELSE PRINT '   [SKIP] ai.data_ownership_violations_history ya existe';

        -- =================================================================
        -- B) CREATE PROCEDURE dbo.sp_check_inv_data_ownership_no_duplication
        -- =================================================================
        IF OBJECT_ID('dbo.sp_check_inv_data_ownership_no_duplication', 'P') IS NOT NULL EXEC sp_executesql N'DROP PROCEDURE dbo.sp_check_inv_data_ownership_no_duplication';
        EXEC sp_executesql N'CREATE PROCEDURE dbo.sp_check_inv_data_ownership_no_duplication @verbose BIT = 0 AS BEGIN SET NOCOUNT ON; DECLARE @total_violations INT = 0; DECLARE @check_name NVARCHAR(100); DECLARE @schema_table NVARCHAR(200); DECLARE @cnt INT; DECLARE @sample NVARCHAR(2000); DECLARE @status NVARCHAR(20); DECLARE @t0 DATETIME2(7); SET @t0 = SYSUTCDATETIME(); SET @check_name = N''CHECK1_cs_customer_name''; SET @schema_table = N''quality.customer_satisfaction''; SET @cnt = 0; SET @sample = NULL; SET @status = N''PASS''; IF EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA=N''quality'' AND TABLE_NAME=N''customer_satisfaction'' AND COLUMN_NAME=N''customer_name'') BEGIN SELECT @cnt = COUNT(*), @sample = MIN(cs.customer_name + N'' vs '' + ec.customer_name) FROM quality.customer_satisfaction cs JOIN engineering.customers ec ON cs.customer_id = ec.id WHERE cs.customer_name IS NOT NULL AND cs.customer_name != ec.customer_name; IF @cnt > 0 BEGIN SET @status = N''FAIL''; SET @total_violations = @total_violations + @cnt; END END INSERT INTO ai.data_ownership_violations_history (check_name, schema_table, violations_count, sample_violation, status) VALUES (@check_name, @schema_table, @cnt, @sample, @status); SET @check_name = N''CHECK2_ppap_customer_name''; SET @schema_table = N''quality.ppap_submissions''; SET @cnt = 0; SET @sample = NULL; SET @status = N''PASS''; IF EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA=N''quality'' AND TABLE_NAME=N''ppap_submissions'' AND COLUMN_NAME=N''customer_name'') BEGIN SELECT @cnt = COUNT(*), @sample = MIN(ps.customer_name + N'' vs '' + ec.customer_name) FROM quality.ppap_submissions ps JOIN engineering.customers ec ON ps.customer_id = ec.id WHERE ISNULL(ps.is_demo_data, 0) = 0 AND ps.customer_name IS NOT NULL AND ps.customer_name != ec.customer_name; IF @cnt > 0 BEGIN SET @status = N''FAIL''; SET @total_violations = @total_violations + @cnt; END END INSERT INTO ai.data_ownership_violations_history (check_name, schema_table, violations_count, sample_violation, status) VALUES (@check_name, @schema_table, @cnt, @sample, @status); SET @check_name = N''CHECK3_subcontract_supplier_name''; SET @schema_table = N''procurement.subcontract_orders''; SET @cnt = 0; SET @sample = NULL; SET @status = N''PASS''; IF EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA=N''procurement'' AND TABLE_NAME=N''subcontract_orders'' AND COLUMN_NAME=N''supplier_name'') AND EXISTS (SELECT 1 FROM sys.tables WHERE schema_id=SCHEMA_ID(N''procurement'') AND name=N''subcontract_orders'') BEGIN SELECT @cnt = COUNT(*), @sample = MIN(so.supplier_name + N'' vs '' + s.name) FROM procurement.subcontract_orders so JOIN master.suppliers s ON so.supplier_id = s.id WHERE so.supplier_name IS NOT NULL AND so.supplier_name != s.name; IF @cnt > 0 BEGIN SET @status = N''FAIL''; SET @total_violations = @total_violations + @cnt; END END INSERT INTO ai.data_ownership_violations_history (check_name, schema_table, violations_count, sample_violation, status) VALUES (@check_name, @schema_table, @cnt, @sample, @status); SET @check_name = N''CHECK4_suppliers_score_no_sync''; SET @schema_table = N''master.suppliers''; SET @cnt = 0; SET @sample = NULL; SET @status = N''PASS''; DECLARE @v_score_orphan INT = 0; DECLARE @v_sync_trigger INT = 0; IF EXISTS (SELECT 1 FROM sys.tables WHERE schema_id=SCHEMA_ID(N''master'') AND name=N''suppliers'') BEGIN SELECT @v_score_orphan = COUNT(*) FROM master.suppliers WHERE quality_score IS NOT NULL OR delivery_score IS NOT NULL OR overall_score IS NOT NULL; SELECT @v_sync_trigger = COUNT(*) FROM sys.triggers t JOIN sys.tables tb ON t.parent_id = tb.object_id WHERE schema_name(tb.schema_id) = N''procurement'' AND tb.name = N''supplier_ratings'' AND OBJECT_DEFINITION(t.object_id) LIKE N''%master.suppliers%''; IF @v_score_orphan > 0 AND @v_sync_trigger = 0 BEGIN SET @cnt = @v_score_orphan; SET @status = N''WARN''; SET @sample = CAST(@v_score_orphan AS NVARCHAR) + N'' suppliers con scores sin trigger sync desde procurement.supplier_ratings''; END END INSERT INTO ai.data_ownership_violations_history (check_name, schema_table, violations_count, sample_violation, status) VALUES (@check_name, @schema_table, @cnt, @sample, @status); SET @check_name = N''CHECK5_supplier_materials_no_fk''; SET @schema_table = N''supply.supplier_materials''; SET @cnt = 0; SET @sample = NULL; SET @status = N''PASS''; IF EXISTS (SELECT 1 FROM sys.tables WHERE schema_id=SCHEMA_ID(N''supply'') AND name=N''supplier_materials'') BEGIN DECLARE @v_sm_fk INT = 0; SELECT @v_sm_fk = COUNT(*) FROM sys.foreign_keys fk JOIN sys.tables tp ON fk.parent_object_id = tp.object_id JOIN sys.tables tr ON fk.referenced_object_id = tr.object_id WHERE schema_name(tp.schema_id) = N''supply'' AND tp.name = N''supplier_materials'' AND schema_name(tr.schema_id) = N''master'' AND tr.name = N''materials''; IF @v_sm_fk = 0 BEGIN SET @cnt = 1; SET @status = N''WARN''; SET @sample = N''supply.supplier_materials: sin FK a master.materials, material_name es texto libre''; END END INSERT INTO ai.data_ownership_violations_history (check_name, schema_table, violations_count, sample_violation, status) VALUES (@check_name, @schema_table, @cnt, @sample, @status); SET @check_name = N''CHECK6_cross_schema_sql_objects''; SET @schema_table = N''sys.sql_modules''; SET @cnt = 0; SET @sample = NULL; SET @status = N''PASS''; SELECT @cnt = COUNT(DISTINCT o.object_id) FROM sys.sql_modules m JOIN sys.objects o ON m.object_id = o.object_id WHERE (schema_name(o.schema_id) = N''engineering'' AND m.definition LIKE N''%INSERT INTO production.%'') OR (schema_name(o.schema_id) = N''supply'' AND m.definition LIKE N''%INSERT INTO master.suppliers%'') OR (schema_name(o.schema_id) = N''quality'' AND m.definition LIKE N''%INSERT INTO engineering.%''); IF @cnt > 0 BEGIN SET @status = N''WARN''; SET @sample = CAST(@cnt AS NVARCHAR) + N'' objetos T-SQL con INSERT cross-schema no autorizado''; END INSERT INTO ai.data_ownership_violations_history (check_name, schema_table, violations_count, sample_violation, status) VALUES (@check_name, @schema_table, @cnt, @sample, @status); DECLARE @exec_ms INT = DATEDIFF(MILLISECOND, @t0, SYSUTCDATETIME()); DECLARE @fail_count INT = (SELECT COUNT(*) FROM ai.data_ownership_violations_history WHERE status = N''FAIL'' AND checked_at >= @t0); DECLARE @warn_count INT = (SELECT COUNT(*) FROM ai.data_ownership_violations_history WHERE status = N''WARN'' AND checked_at >= @t0); DECLARE @passed BIT = CASE WHEN @fail_count = 0 THEN 1 ELSE 0 END; INSERT INTO dbo.invariant_check_results (invariant_code, check_at, passed, violations_count, sample_violation, execution_ms) VALUES (N''INV-DATA-OWNERSHIP-NO-DUPLICATION'', SYSUTCDATETIME(), @passed, @fail_count + @warn_count, CASE WHEN @fail_count > 0 THEN N''FAILs: '' + CAST(@fail_count AS NVARCHAR) + N'' WARNs: '' + CAST(@warn_count AS NVARCHAR) ELSE N''0 FAILs, '' + CAST(@warn_count AS NVARCHAR) + N'' WARNs'' END, @exec_ms); IF @verbose = 1 BEGIN SELECT check_name, schema_table, violations_count, status, sample_violation, checked_at FROM ai.data_ownership_violations_history WHERE checked_at >= @t0 ORDER BY check_name; END SELECT @passed AS passed, @fail_count AS fail_count, @warn_count AS warn_count, @exec_ms AS execution_ms; END';
        PRINT '   [OK] CREATE PROCEDURE dbo.sp_check_inv_data_ownership_no_duplication (6 checks)';

        EXEC sys.sp_addextendedproperty @name = N'MS_Description', @value = N'V731 Pilar4 DRY Ownership: Invariante INV-DATA-OWNERSHIP-NO-DUPLICATION. 6 checks: (1) customer_name divergido en quality.customer_satisfaction, (2) ppap_submissions, (3) subcontract_orders supplier_name, (4) master.suppliers scores sin sync, (5) supply.supplier_materials sin FK, (6) objetos T-SQL cross-schema. Registra en ai.data_ownership_violations_history + dbo.invariant_check_results.', @level0type = N'SCHEMA', @level0name = N'dbo', @level1type = N'PROCEDURE', @level1name = N'sp_check_inv_data_ownership_no_duplication';

        -- =================================================================
        -- C) INSERT en dbo.business_invariants
        -- =================================================================
        IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-DATA-OWNERSHIP-NO-DUPLICATION')
        BEGIN
            INSERT INTO dbo.business_invariants (id, code, name, description, category, enforcement_mechanism, violation_severity, is_active)
            VALUES (NEWID(), 'INV-DATA-OWNERSHIP-NO-DUPLICATION',
                'Data Ownership No Duplication',
                'Cada dept es dueno de SU info. Tablas con FK _id NO deben almacenar _name de la tabla referenciada si los datos pueden divergir. 6 checks: customer_name en quality.*, supplier_name en procurement.*, scores en master.suppliers, FK supply.supplier_materials, objetos T-SQL cross-schema.',
                'DRY_OWNERSHIP',
                'PROCEDURE dbo.sp_check_inv_data_ownership_no_duplication (nightly worker)',
                'ERROR',
                1);
            PRINT '   [OK] INSERT dbo.business_invariants INV-DATA-OWNERSHIP-NO-DUPLICATION';
        END
        ELSE PRINT '   [SKIP] INV-DATA-OWNERSHIP-NO-DUPLICATION ya en business_invariants';

        -- =================================================================
        -- D) Backfill datos divergidos REALES
        -- =================================================================

        -- D1) quality.customer_satisfaction: sincronizar customer_name con engineering.customers
        IF EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
                   WHERE TABLE_SCHEMA='quality' AND TABLE_NAME='customer_satisfaction' AND COLUMN_NAME='customer_name')
        BEGIN
            BEGIN TRY
                BEGIN TRANSACTION tx_cs;
                UPDATE cs
                SET cs.customer_name = ec.customer_name, cs.modified_at = SYSUTCDATETIME()
                FROM quality.customer_satisfaction cs
                JOIN engineering.customers ec ON cs.customer_id = ec.id
                WHERE cs.customer_name IS NOT NULL AND cs.customer_name != ec.customer_name;
                SET @rows_affected = @@ROWCOUNT;
                SET @total_backfill = @total_backfill + @rows_affected;
                COMMIT TRANSACTION tx_cs;
                PRINT '   [OK] Backfill quality.customer_satisfaction: ' + CAST(@rows_affected AS NVARCHAR) + ' filas sincronizadas';
            END TRY
            BEGIN CATCH
                IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION tx_cs;
                PRINT '   [WARN] Backfill quality.customer_satisfaction FAILED: ' + ERROR_MESSAGE();
            END CATCH
        END
        ELSE PRINT '   [INFO] quality.customer_satisfaction.customer_name no existe - backfill no aplica';

        -- D2) quality.ppap_submissions: sincronizar customer_name Y product_name
        IF EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
                   WHERE TABLE_SCHEMA='quality' AND TABLE_NAME='ppap_submissions' AND COLUMN_NAME='customer_name')
        BEGIN
            BEGIN TRY
                BEGIN TRANSACTION tx_ppap;
                -- Sincronizar customer_name
                UPDATE ps
                SET ps.customer_name = ec.customer_name, ps.modified_at = SYSUTCDATETIME()
                FROM quality.ppap_submissions ps
                JOIN engineering.customers ec ON ps.customer_id = ec.id
                WHERE ps.customer_name IS NOT NULL AND ps.customer_name != ec.customer_name;
                SET @rows_affected = @@ROWCOUNT;
                SET @total_backfill = @total_backfill + @rows_affected;
                PRINT '   [OK] Backfill quality.ppap_submissions.customer_name: ' + CAST(@rows_affected AS NVARCHAR) + ' filas';

                -- Sincronizar product_name si la columna existe
                IF EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
                           WHERE TABLE_SCHEMA='quality' AND TABLE_NAME='ppap_submissions' AND COLUMN_NAME='product_name')
                BEGIN
                    UPDATE ps
                    SET ps.product_name = ep.name, ps.modified_at = SYSUTCDATETIME()
                    FROM quality.ppap_submissions ps
                    JOIN engineering.products ep ON ps.product_id = ep.id
                    WHERE ps.product_name IS NOT NULL AND ps.product_name != ep.name;
                    SET @rows_affected = @@ROWCOUNT;
                    SET @total_backfill = @total_backfill + @rows_affected;
                    PRINT '   [OK] Backfill quality.ppap_submissions.product_name: ' + CAST(@rows_affected AS NVARCHAR) + ' filas';
                END

                COMMIT TRANSACTION tx_ppap;
            END TRY
            BEGIN CATCH
                IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION tx_ppap;
                PRINT '   [WARN] Backfill quality.ppap_submissions FAILED: ' + ERROR_MESSAGE();
            END CATCH
        END
        ELSE PRINT '   [INFO] quality.ppap_submissions.customer_name no existe - backfill no aplica';

        PRINT '   [OK] Total filas backfill sincronizadas: ' + CAST(@total_backfill AS NVARCHAR);

        -- =================================================================
        -- E) Primera ejecucion del invariante post-backfill
        -- =================================================================
        PRINT '   [SMOKE] Ejecutando sp_check_inv_data_ownership_no_duplication @verbose=1 ...';
        EXEC dbo.sp_check_inv_data_ownership_no_duplication @verbose = 1;
        PRINT '   [OK] Primera ejecucion invariante completada';

        -- =================================================================
        -- Registrar V731 en migration_history
        -- =================================================================
        INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
        VALUES ('731', 'V731_inv_data_ownership_no_duplication.sql', '__V731_INV_DATA_OWNERSHIP__', SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());

        PRINT '   V731 APPLY OK - INV-DATA-OWNERSHIP-NO-DUPLICATION activo';
        PRINT '   Tabla ai.data_ownership_violations_history creada';
        PRINT '   Backfill total: ' + CAST(@total_backfill AS NVARCHAR) + ' filas sincronizadas';
    END TRY
    BEGIN CATCH
        PRINT '   V731 FAILED: ' + ERROR_MESSAGE();
        PRINT '   Linea: ' + CAST(ERROR_LINE() AS NVARCHAR);
        THROW;
    END CATCH
END
GO
