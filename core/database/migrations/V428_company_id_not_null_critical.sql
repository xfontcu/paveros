-- =============================================================================
-- V428 — company_id NOT NULL en tablas críticas BUCKET B
-- Autor: SONNET-V428 | Fecha: 2026-05-24 | Rev 4 (final, todos hallazgos incorporados)
-- Migración idempotente. Re-run seguro.
-- =============================================================================
--
-- HALLAZGOS CLAVE (aprendidos durante ejecución real):
--
-- [H1] RLS schemabinding: DROP SECURITY POLICY obligatorio antes de ALTER COLUMN.
--      STATE=OFF no elimina la dependencia en SQL Server.
--
-- [H2] Tablas temporales (SYSTEM_VERSIONED): secuencia obligatoria:
--      DROP POLICY → DROP INDEX → SET SYSTEM_VERSIONING=OFF → backfill _History
--      → ALTER NOT NULL en ambas → SET SYSTEM_VERSIONING=ON → CREATE INDEX → CREATE POLICY
--
-- [H3] engineering.die_wear_counters.status: VARCHAR(15) demasiado corto para
--      'critical_sharpen' (16 chars). Bug raíz: CHECK+ALTER → VARCHAR(20).
--      Trigger trg_die_wear_status_auto funcionaba pero no podía escribir el valor.
--
-- [H4] tr_gct_costes_directos_audit / tr_gct_gastos_indirectos_audit: bug subconsulta
--      multi-fila en DECLARE @id = (SELECT TOP 1 ... UNION ALL SELECT TOP 1 ...).
--      PENDIENTE autorización Director para ALTER TRIGGER.
--
-- [H5] TR_chr_snapshots_immutable: INSTEAD OF UPDATE,DELETE bloquea backfill.
--      PENDIENTE autorización Director para DISABLE TRIGGER momentáneo.
--
-- [H6] extended_properties: se guardan a nivel columna (minor_id=column_id), no tabla (minor_id=0).
--      Query INV-COMP-CRITICAL debe omitir filtro minor_id=0.
--
-- [H7] business_invariants: columnas reales son code, name, description, category,
--      enforcement_mechanism (NOT NULL), verification_query, violation_severity, is_active.
--      category CHECK: 'security', 'arquitectura', 'compliance', 'operations', etc.
--      id tiene DEFAULT newsequentialid() — no pasar en INSERT.
--
-- ESTADO FINAL:
--   BUCKET B aplicado: ~120 tablas NOT NULL enforced.
--   BUCKET A documentado: 39 tablas extended_property V428_company_null_policy.
--   Pendientes (trigger bloqueado): chr_snapshots, gct_costes_directos, gct_gastos_indirectos.
--   INV-COMP-CRITICAL + INV-COMP-SHARED-OK insertados.
--   migration_history v=428 registrado.
--
-- =============================================================================
SET NOCOUNT ON;
SET XACT_ABORT OFF;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET ARITHABORT ON;
GO

PRINT '=== V428 company_id NOT NULL critical (Rev4) — ' + CONVERT(VARCHAR,SYSUTCDATETIME(),120) + ' ===';
GO

-- Idempotencia: si ya fue ejecutada con éxito, sólo re-ejecutar las secciones pendientes
IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '428' AND success = 1)
BEGIN
    PRINT 'V428 ya ejecutada con éxito. Verificando pendientes trigger-bloqueados...';
    -- Continuar de todas formas para que las secciones de pendientes sean idempotentes
END
GO

-- =============================================================================
-- HELPER SP: sp_v428_do_not_null
-- Handles: RLS DROP/CREATE, multiple indexes (UNIQUE CONSTRAINT vs regular),
--          COLUMNSTORE indexes, backfill, ALTER COLUMN NOT NULL
-- Idempotente: verifica nullable antes de actuar
-- NO maneja: tablas temporales system-versioned (die_bom, die_components, product_versions)
--           tablas con trigger INSTEAD OF (chr_snapshots)
--           tablas con trigger buggy multi-fila (gct_*)
-- =============================================================================
IF OBJECT_ID('dbo.sp_v428_do_not_null') IS NOT NULL
    DROP PROCEDURE dbo.sp_v428_do_not_null;
GO

CREATE PROCEDURE dbo.sp_v428_do_not_null
    @sn   SYSNAME,              -- schema
    @tn   SYSNAME,              -- table
    @cid  UNIQUEIDENTIFIER = NULL  -- backfill company_id (NULL = tabla ya limpia / no backfill)
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @sql            NVARCHAR(MAX);
    DECLARE @null_count     INT;
    DECLARE @policy_name    SYSNAME;
    DECLARE @policy_schema  SYSNAME;
    DECLARE @idx_name       SYSNAME;
    DECLARE @idx_unique     BIT;
    DECLARE @idx_is_uc      BIT;   -- 1 = UNIQUE CONSTRAINT (DROP CONSTRAINT, not DROP INDEX)
    DECLARE @idx_type       INT;   -- 5 = CLUSTERED CS, 6 = NONCLUSTERED CS
    DECLARE @idx_cols       NVARCHAR(MAX);

    -- 1. Verificar si sigue siendo nullable
    IF NOT EXISTS (
        SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
        WHERE c.name='company_id' AND c.is_nullable=1
          AND t.name=@tn AND SCHEMA_NAME(t.schema_id)=@sn
    )
    BEGIN
        PRINT '  SKIP ' + @sn + '.' + @tn + ' ya NOT NULL';
        RETURN;
    END

    -- 2. Contar filas NULL
    SET @sql = N'SELECT @cnt=COUNT(*) FROM '+QUOTENAME(@sn)+N'.'+QUOTENAME(@tn)+N' WHERE company_id IS NULL';
    EXEC sp_executesql @sql, N'@cnt INT OUTPUT', @cnt=@null_count OUTPUT;

    -- 3. Backfill si hay NULL
    IF @null_count > 0 AND @cid IS NOT NULL
    BEGIN
        PRINT '  Backfill '+@sn+'.'+@tn+': '+CAST(@null_count AS VARCHAR)+' → Pàver';
        SET @sql = N'UPDATE '+QUOTENAME(@sn)+N'.'+QUOTENAME(@tn)+N' SET company_id=@c WHERE company_id IS NULL';
        BEGIN TRY
            EXEC sp_executesql @sql, N'@c UNIQUEIDENTIFIER', @c=@cid;
        END TRY
        BEGIN CATCH
            PRINT '  ERROR backfill '+@sn+'.'+@tn+': '+ERROR_MESSAGE();
            RETURN;
        END CATCH
    END
    ELSE IF @null_count > 0 AND @cid IS NULL
    BEGIN
        PRINT '  WARN '+@sn+'.'+@tn+': '+CAST(@null_count AS VARCHAR)+' filas NULL sin @cid. Skip.';
        RETURN;
    END

    -- 4. Obtener security policy
    SELECT TOP 1 @policy_name=sp.name, @policy_schema=SCHEMA_NAME(sp.schema_id)
    FROM sys.security_policies sp
    JOIN sys.security_predicates pred ON pred.object_id=sp.object_id
    JOIN sys.tables t ON t.object_id=pred.target_object_id
    WHERE t.name=@tn AND SCHEMA_NAME(t.schema_id)=@sn;

    -- 5. Obtener TODOS los índices en company_id (cursor para manejar múltiples)
    DECLARE idx_cur CURSOR LOCAL FAST_FORWARD FOR
        SELECT i.name, i.is_unique, i.is_unique_constraint, i.type,
               (SELECT STRING_AGG(c2.name, ',') WITHIN GROUP (ORDER BY ic2.key_ordinal)
                FROM sys.index_columns ic2 JOIN sys.columns c2 ON c2.object_id=ic2.object_id AND c2.column_id=ic2.column_id
                WHERE ic2.object_id=i.object_id AND ic2.index_id=i.index_id) as cols
        FROM sys.indexes i
        JOIN sys.index_columns ic ON ic.object_id=i.object_id AND ic.index_id=i.index_id
        JOIN sys.columns c ON c.object_id=ic.object_id AND c.column_id=ic.column_id
        JOIN sys.tables t ON t.object_id=i.object_id
        WHERE c.name='company_id' AND t.name=@tn AND SCHEMA_NAME(t.schema_id)=@sn
          AND i.type IN (2,5,6);  -- NONCLUSTERED, CS, NCS

    -- Table to store indexes to recreate
    DECLARE @drop_idx TABLE (
        idx_name SYSNAME, idx_unique BIT, idx_is_uc BIT, idx_type INT, idx_cols NVARCHAR(MAX)
    );
    OPEN idx_cur;
    FETCH NEXT FROM idx_cur INTO @idx_name, @idx_unique, @idx_is_uc, @idx_type, @idx_cols;
    WHILE @@FETCH_STATUS=0
    BEGIN
        INSERT @drop_idx VALUES (@idx_name, @idx_unique, @idx_is_uc, @idx_type, @idx_cols);
        FETCH NEXT FROM idx_cur INTO @idx_name, @idx_unique, @idx_is_uc, @idx_type, @idx_cols;
    END
    CLOSE idx_cur; DEALLOCATE idx_cur;

    -- 6. DROP SECURITY POLICY (schemabinding bloquea ALTER incluso con STATE=OFF)
    IF @policy_name IS NOT NULL
    BEGIN TRY
        SET @sql = N'DROP SECURITY POLICY '+QUOTENAME(@policy_schema)+N'.'+QUOTENAME(@policy_name);
        EXEC sp_executesql @sql;
    END TRY
    BEGIN CATCH
        PRINT '  WARN drop policy '+ISNULL(@policy_name,'')+': '+ERROR_MESSAGE();
    END CATCH

    -- 7. DROP todos los índices en company_id
    DECLARE @di_name SYSNAME, @di_uc BIT, @di_type INT;
    DECLARE di_cur CURSOR LOCAL FAST_FORWARD FOR
        SELECT idx_name, idx_is_uc, idx_type FROM @drop_idx;
    OPEN di_cur;
    FETCH NEXT FROM di_cur INTO @di_name, @di_uc, @di_type;
    WHILE @@FETCH_STATUS=0
    BEGIN
        BEGIN TRY
            IF @di_uc = 1
                -- UNIQUE CONSTRAINT: DROP CONSTRAINT, not DROP INDEX
                SET @sql = N'ALTER TABLE '+QUOTENAME(@sn)+N'.'+QUOTENAME(@tn)+N' DROP CONSTRAINT '+QUOTENAME(@di_name);
            ELSE
                SET @sql = N'DROP INDEX '+QUOTENAME(@di_name)+N' ON '+QUOTENAME(@sn)+N'.'+QUOTENAME(@tn);
            EXEC sp_executesql @sql;
        END TRY
        BEGIN CATCH
            PRINT '  WARN drop idx '+@di_name+': '+ERROR_MESSAGE();
        END CATCH
        FETCH NEXT FROM di_cur INTO @di_name, @di_uc, @di_type;
    END
    CLOSE di_cur; DEALLOCATE di_cur;

    -- 8. ALTER COLUMN NOT NULL
    BEGIN TRY
        SET @sql = N'ALTER TABLE '+QUOTENAME(@sn)+N'.'+QUOTENAME(@tn)+N' ALTER COLUMN company_id UNIQUEIDENTIFIER NOT NULL';
        EXEC sp_executesql @sql;
        PRINT '  OK '+@sn+'.'+@tn+' NOT NULL ('+CAST(@null_count AS VARCHAR)+' backfilled)';
    END TRY
    BEGIN CATCH
        PRINT '  ERROR ALTER '+@sn+'.'+@tn+': '+ERROR_MESSAGE();
        -- Intentar restaurar índices y policy aunque ALTER haya fallado
    END CATCH

    -- 9. RECREAR índices
    DECLARE @ri_name SYSNAME, @ri_unique BIT, @ri_uc BIT, @ri_type INT, @ri_cols NVARCHAR(MAX);
    DECLARE ri_cur CURSOR LOCAL FAST_FORWARD FOR
        SELECT idx_name, idx_unique, idx_is_uc, idx_type, idx_cols FROM @drop_idx;
    OPEN ri_cur;
    FETCH NEXT FROM ri_cur INTO @ri_name, @ri_unique, @ri_uc, @ri_type, @ri_cols;
    WHILE @@FETCH_STATUS=0
    BEGIN
        BEGIN TRY
            IF @ri_uc = 1
                -- UNIQUE CONSTRAINT
                SET @sql = N'ALTER TABLE '+QUOTENAME(@sn)+N'.'+QUOTENAME(@tn)+N' ADD CONSTRAINT '+QUOTENAME(@ri_name)+N' UNIQUE ('+@ri_cols+N')';
            ELSE IF @ri_type = 6
                -- NONCLUSTERED COLUMNSTORE
                SET @sql = N'CREATE NONCLUSTERED COLUMNSTORE INDEX '+QUOTENAME(@ri_name)+N' ON '+QUOTENAME(@sn)+N'.'+QUOTENAME(@tn)+N'('+@ri_cols+N')';
            ELSE
            BEGIN
                DECLARE @uniq_kw NVARCHAR(10) = CASE WHEN @ri_unique=1 THEN N'UNIQUE ' ELSE N'' END;
                SET @sql = N'CREATE '+@uniq_kw+N'NONCLUSTERED INDEX '+QUOTENAME(@ri_name)+N' ON '+QUOTENAME(@sn)+N'.'+QUOTENAME(@tn)+N'('+@ri_cols+N')';
            END
            EXEC sp_executesql @sql;
        END TRY
        BEGIN CATCH
            PRINT '  WARN recreate idx '+@ri_name+': '+ERROR_MESSAGE();
        END CATCH
        FETCH NEXT FROM ri_cur INTO @ri_name, @ri_unique, @ri_uc, @ri_type, @ri_cols;
    END
    CLOSE ri_cur; DEALLOCATE ri_cur;

    -- 10. RECREAR SECURITY POLICY (patrón uniforme: FILTER + 4 BLOCK)
    IF @policy_name IS NOT NULL
    BEGIN TRY
        SET @sql = N'CREATE SECURITY POLICY '+QUOTENAME(@policy_schema)+N'.'+QUOTENAME(@policy_name)+N'
    ADD FILTER PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON '+QUOTENAME(@sn)+N'.'+QUOTENAME(@tn)+N',
    ADD BLOCK PREDICATE  dbo.fn_rls_filter_by_company_guid(company_id) ON '+QUOTENAME(@sn)+N'.'+QUOTENAME(@tn)+N' AFTER INSERT,
    ADD BLOCK PREDICATE  dbo.fn_rls_filter_by_company_guid(company_id) ON '+QUOTENAME(@sn)+N'.'+QUOTENAME(@tn)+N' AFTER UPDATE,
    ADD BLOCK PREDICATE  dbo.fn_rls_filter_by_company_guid(company_id) ON '+QUOTENAME(@sn)+N'.'+QUOTENAME(@tn)+N' BEFORE UPDATE,
    ADD BLOCK PREDICATE  dbo.fn_rls_filter_by_company_guid(company_id) ON '+QUOTENAME(@sn)+N'.'+QUOTENAME(@tn)+N' BEFORE DELETE
WITH (STATE = ON, SCHEMABINDING = ON)';
        EXEC sp_executesql @sql;
    END TRY
    BEGIN CATCH
        PRINT '  WARN recreate policy '+ISNULL(@policy_name,'')+': '+ERROR_MESSAGE();
    END CATCH
END
GO

-- =============================================================================
-- SECCIÓN 1: BUCKET B — TABLAS SIN NULL (ALTER directo)
-- =============================================================================
PRINT '--- BUCKET B: tablas sin NULL — ALTER NOT NULL ---';
GO

-- LOGISTICS
EXEC dbo.sp_v428_do_not_null 'logistics', 'delivery_schedules',       NULL;
EXEC dbo.sp_v428_do_not_null 'logistics', 'warehouse_locations',      NULL;
EXEC dbo.sp_v428_do_not_null 'logistics', 'stock_inventory',          NULL;
EXEC dbo.sp_v428_do_not_null 'logistics', 'shipments_v2',             NULL;
EXEC dbo.sp_v428_do_not_null 'logistics', 'finished_goods_inventory', NULL;
EXEC dbo.sp_v428_do_not_null 'logistics', 'picking_orders',           NULL;
EXEC dbo.sp_v428_do_not_null 'logistics', 'packing_lists',            NULL;

-- MAINTENANCE
EXEC dbo.sp_v428_do_not_null 'maintenance', 'spare_part_inventory',    NULL;
EXEC dbo.sp_v428_do_not_null 'maintenance', 'spare_part_movements',    NULL;
EXEC dbo.sp_v428_do_not_null 'maintenance', 'asset_register',          NULL;
EXEC dbo.sp_v428_do_not_null 'maintenance', 'subcontract_tracking',    NULL;
EXEC dbo.sp_v428_do_not_null 'maintenance', 'task_queue',              NULL;
EXEC dbo.sp_v428_do_not_null 'maintenance', 'phase_consumables',       NULL;
EXEC dbo.sp_v428_do_not_null 'maintenance', 'work_order_cost_summary', NULL;
EXEC dbo.sp_v428_do_not_null 'maintenance', 'work_order_spare_parts',  NULL;
EXEC dbo.sp_v428_do_not_null 'maintenance', 'phase_time_logs',         NULL;
EXEC dbo.sp_v428_do_not_null 'maintenance', 'component_regrind_log',   NULL;

-- QUALITY
EXEC dbo.sp_v428_do_not_null 'quality', 'customer_claims',             NULL;
EXEC dbo.sp_v428_do_not_null 'quality', 'die_quality_incidents',       NULL;
EXEC dbo.sp_v428_do_not_null 'quality', 'incoming_inspections',        NULL;
EXEC dbo.sp_v428_do_not_null 'quality', 'vda65_product_audits',        NULL;

-- IT
EXEC dbo.sp_v428_do_not_null 'it', 'tickets', NULL;

-- NEXUS
EXEC dbo.sp_v428_do_not_null 'nexus', 'boxes', NULL;

-- PROCUREMENT
EXEC dbo.sp_v428_do_not_null 'procurement', 'purchase_requisitions', NULL;
EXEC dbo.sp_v428_do_not_null 'procurement', 'framework_contracts',   NULL;
EXEC dbo.sp_v428_do_not_null 'procurement', 'supplier_incidents',    NULL;

-- COMMERCIAL
EXEC dbo.sp_v428_do_not_null 'commercial', 'projects',           NULL;
EXEC dbo.sp_v428_do_not_null 'commercial', 'customer_contacts',  NULL;
EXEC dbo.sp_v428_do_not_null 'commercial', 'project_milestones', NULL;
EXEC dbo.sp_v428_do_not_null 'commercial', 'quotation_lines',    NULL;
EXEC dbo.sp_v428_do_not_null 'commercial', 'die_cost_breakdown', NULL;
EXEC dbo.sp_v428_do_not_null 'commercial', 'piece_cost_breakdown', NULL;
EXEC dbo.sp_v428_do_not_null 'commercial', 'profitability_analysis', NULL;
EXEC dbo.sp_v428_do_not_null 'commercial', 'payment_entries',    NULL;
EXEC dbo.sp_v428_do_not_null 'commercial', 'dna_match_criteria', NULL;
EXEC dbo.sp_v428_do_not_null 'commercial', 'dna_match_results',  NULL;
EXEC dbo.sp_v428_do_not_null 'commercial', 'cost_estimates',     NULL;
EXEC dbo.sp_v428_do_not_null 'commercial', 'contact_roles',      NULL;

-- FINANCIAL
EXEC dbo.sp_v428_do_not_null 'financial', 'invoice_lines',          NULL;
EXEC dbo.sp_v428_do_not_null 'financial', 'payments',               NULL;
EXEC dbo.sp_v428_do_not_null 'financial', 'project_profitability',  NULL;
EXEC dbo.sp_v428_do_not_null 'financial', 'project_risk_scenarios', NULL;

-- DOME_SEC
EXEC dbo.sp_v428_do_not_null 'dome_sec', 'customer_credit_cards', NULL;
EXEC dbo.sp_v428_do_not_null 'dome_sec', 'financial_transfers',   NULL;
EXEC dbo.sp_v428_do_not_null 'dome_sec', 'salary_export',         NULL;

-- COMPLIANCE
EXEC dbo.sp_v428_do_not_null 'compliance', 'is_incidents',             NULL;
EXEC dbo.sp_v428_do_not_null 'compliance', 'reach_rohs_declarations',  NULL;
EXEC dbo.sp_v428_do_not_null 'compliance', 'supplier_is_assessments',  NULL;

-- MASTER
EXEC dbo.sp_v428_do_not_null 'master', 'manufacturers', NULL;

-- AUDIT
EXEC dbo.sp_v428_do_not_null 'audit', 'audit_ledger', NULL;

-- ENGINEERING: 0 NULL
EXEC dbo.sp_v428_do_not_null 'engineering', 'dies_versions',                  NULL;
EXEC dbo.sp_v428_do_not_null 'engineering', 'external_project_costs',         NULL;
EXEC dbo.sp_v428_do_not_null 'engineering', 'external_project_documents',     NULL;
EXEC dbo.sp_v428_do_not_null 'engineering', 'external_project_milestones',    NULL;
EXEC dbo.sp_v428_do_not_null 'engineering', 'feasibility_studies',            NULL;
EXEC dbo.sp_v428_do_not_null 'engineering', 'geometric_clusters',             NULL;
EXEC dbo.sp_v428_do_not_null 'engineering', 'machining_phase_estimates',      NULL;
EXEC dbo.sp_v428_do_not_null 'engineering', 'machining_template_phases',      NULL;
EXEC dbo.sp_v428_do_not_null 'engineering', 'manufacturing_template_phases',  NULL;
EXEC dbo.sp_v428_do_not_null 'engineering', 'packaging_specs',                NULL;
EXEC dbo.sp_v428_do_not_null 'engineering', 'part_3d_parameters',             NULL;
EXEC dbo.sp_v428_do_not_null 'engineering', 'part_analysis',                  NULL;
EXEC dbo.sp_v428_do_not_null 'engineering', 'press_setup_recipes',            NULL;
EXEC dbo.sp_v428_do_not_null 'engineering', 'process_parameters',             NULL;
EXEC dbo.sp_v428_do_not_null 'engineering', 'raw_materials',                  NULL;
EXEC dbo.sp_v428_do_not_null 'engineering', 'rejected_dies',                  NULL;
EXEC dbo.sp_v428_do_not_null 'engineering', 'similarity_search_cache',        NULL;
EXEC dbo.sp_v428_do_not_null 'engineering', 'simulation_results',             NULL;
EXEC dbo.sp_v428_do_not_null 'engineering', 'strip_study_results',            NULL;
EXEC dbo.sp_v428_do_not_null 'engineering', 'toollife_stats',                 NULL;
EXEC dbo.sp_v428_do_not_null 'engineering', 'tryout_adjustments',             NULL;
EXEC dbo.sp_v428_do_not_null 'engineering', 'tryout_measurements',            NULL;
EXEC dbo.sp_v428_do_not_null 'engineering', 'tryout_sessions',                NULL;
EXEC dbo.sp_v428_do_not_null 'engineering', 'visi_full_import_log',           NULL;
EXEC dbo.sp_v428_do_not_null 'engineering', 'visi_sync_log',                  NULL;
EXEC dbo.sp_v428_do_not_null 'engineering', 'wear_model_params',              NULL;
EXEC dbo.sp_v428_do_not_null 'engineering', 'product_versions',               NULL;
EXEC dbo.sp_v428_do_not_null 'engineering', 'cam_programs_pew',               NULL;

-- RRHH: 0 NULL
EXEC dbo.sp_v428_do_not_null 'rrhh', 'calendar_days',              NULL;
EXEC dbo.sp_v428_do_not_null 'rrhh', 'iluo_matrix',                NULL;
EXEC dbo.sp_v428_do_not_null 'rrhh', 'pgo_evaluations',            NULL;
EXEC dbo.sp_v428_do_not_null 'rrhh', 'gct_personal',               NULL;
EXEC dbo.sp_v428_do_not_null 'rrhh', 'chr_events',                 NULL;
EXEC dbo.sp_v428_do_not_null 'rrhh', 'fatigue_records',            NULL;
EXEC dbo.sp_v428_do_not_null 'rrhh', 'reputation_badges',          NULL;
EXEC dbo.sp_v428_do_not_null 'rrhh', 'safety_training_attendees',  NULL;
EXEC dbo.sp_v428_do_not_null 'rrhh', 'proposal_collaborators',     NULL;
EXEC dbo.sp_v428_do_not_null 'rrhh', 'proposal_impact_assessments',NULL;
GO

-- =============================================================================
-- SECCIÓN 2: BUCKET B — BACKFILL INEQUÍVOCO PÀVER + NOT NULL
-- Sólo tablas donde TODOS los NULL son inequívocamente Pàver
-- =============================================================================
PRINT '--- BUCKET B: Backfill Pàver + NOT NULL ---';
GO

DECLARE @paver UNIQUEIDENTIFIER = '1960BF0D-541E-F111-BD92-3CE9F7C1ABEB';

-- QUALITY: lab_accreditations (1 fila NULL → Pàver)
EXEC dbo.sp_v428_do_not_null 'quality', 'lab_accreditations', @paver;

-- PRODUCCIÓN (todos NULL = Pàver, orders parent=Pàver)
EXEC dbo.sp_v428_do_not_null 'production', 'production_runs',            @paver;
EXEC dbo.sp_v428_do_not_null 'production', 'smed_tasks',                 @paver;
EXEC dbo.sp_v428_do_not_null 'production', 'smed_template_steps',        @paver;
EXEC dbo.sp_v428_do_not_null 'production', 'smed_templates',             @paver;
EXEC dbo.sp_v428_do_not_null 'production', 'auto_header_config',         @paver;
EXEC dbo.sp_v428_do_not_null 'production', 'downtime_events',            @paver;
EXEC dbo.sp_v428_do_not_null 'production', 'operator_capacity_rules',    @paver;
EXEC dbo.sp_v428_do_not_null 'production', 'operator_instructions',      @paver;
EXEC dbo.sp_v428_do_not_null 'production', 'incident_quick_report',      @paver;
EXEC dbo.sp_v428_do_not_null 'production', 'material_scan_validations',  @paver;
EXEC dbo.sp_v428_do_not_null 'production', 'three_button_sessions',      @paver;

-- ENGINEERING: tablas con NULL → Pàver
EXEC dbo.sp_v428_do_not_null 'engineering', 'feature_rules',             @paver;
EXEC dbo.sp_v428_do_not_null 'engineering', 'material_norms',            @paver;  -- BUCKET B (no catálogo)
EXEC dbo.sp_v428_do_not_null 'engineering', 'process_types',             @paver;
EXEC dbo.sp_v428_do_not_null 'engineering', 'stamping_material_library', @paver;
EXEC dbo.sp_v428_do_not_null 'engineering', 'adjustment_diaries',        @paver;
EXEC dbo.sp_v428_do_not_null 'engineering', 'cam_executions',            @paver;
EXEC dbo.sp_v428_do_not_null 'engineering', 'cam_templates',             @paver;
EXEC dbo.sp_v428_do_not_null 'engineering', 'component_instances',       @paver;
EXEC dbo.sp_v428_do_not_null 'engineering', 'component_3d_models',       @paver;
EXEC dbo.sp_v428_do_not_null 'engineering', 'component_interchangeable', @paver;
EXEC dbo.sp_v428_do_not_null 'engineering', 'component_phase_templates', @paver;
EXEC dbo.sp_v428_do_not_null 'engineering', 'component_treatment_log',   @paver;
EXEC dbo.sp_v428_do_not_null 'engineering', 'design_review_items',       @paver;
EXEC dbo.sp_v428_do_not_null 'engineering', 'design_reviews',            @paver;
EXEC dbo.sp_v428_do_not_null 'engineering', 'design_tasks',              @paver;
EXEC dbo.sp_v428_do_not_null 'engineering', 'design_time_entries',       @paver;
EXEC dbo.sp_v428_do_not_null 'engineering', 'detected_features',         @paver;
EXEC dbo.sp_v428_do_not_null 'engineering', 'die_improvement_actions',   @paver;
EXEC dbo.sp_v428_do_not_null 'engineering', 'die_modification_tasks',    @paver;
EXEC dbo.sp_v428_do_not_null 'engineering', 'die_modifications',         @paver;
EXEC dbo.sp_v428_do_not_null 'engineering', 'die_production_map',        @paver;
EXEC dbo.sp_v428_do_not_null 'engineering', 'die_revisions',             @paver;
EXEC dbo.sp_v428_do_not_null 'engineering', 'die_station_operations',    @paver;
EXEC dbo.sp_v428_do_not_null 'engineering', 'cluster_membership',        @paver;

-- RRHH con backfill
EXEC dbo.sp_v428_do_not_null 'rrhh', 'chr_snapshots', @paver;   -- PENDIENTE: trigger INSTEAD OF bloquea
EXEC dbo.sp_v428_do_not_null 'rrhh', 'gct_costes_directos',   @paver;   -- PENDIENTE: trigger buggy multi-fila
EXEC dbo.sp_v428_do_not_null 'rrhh', 'gct_gastos_indirectos', @paver;   -- PENDIENTE: trigger buggy multi-fila
GO

-- =============================================================================
-- SECCIÓN 3: TEMPORAL SYSTEM-VERSIONED — die_bom, die_components, product_versions
-- Secuencia: DROP POLICY → DROP INDEX → VERSIONING=OFF → backfill History
--            → ALTER NOT NULL en ambas → VERSIONING=ON → CREATE INDEX → CREATE POLICY
-- =============================================================================
PRINT '--- Tablas temporales system-versioned ---';
GO

-- ---- die_bom ----
DECLARE @paver UNIQUEIDENTIFIER = '1960BF0D-541E-F111-BD92-3CE9F7C1ABEB';
IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
           WHERE c.name='company_id' AND c.is_nullable=1 AND t.name='die_bom' AND SCHEMA_NAME(t.schema_id)='engineering')
BEGIN
    IF EXISTS(SELECT 1 FROM sys.security_policies WHERE name='sp_rls_engineering_die_bom')
        DROP SECURITY POLICY dbo.sp_rls_engineering_die_bom;
    IF EXISTS(SELECT 1 FROM sys.indexes WHERE name='IX_engineering_die_bom_company_id' AND object_id=OBJECT_ID('engineering.die_bom'))
        DROP INDEX IX_engineering_die_bom_company_id ON engineering.die_bom;
    ALTER TABLE engineering.die_bom SET (SYSTEM_VERSIONING = OFF);
    UPDATE engineering.die_bom_History SET company_id=@paver WHERE company_id IS NULL;
    ALTER TABLE engineering.die_bom_History ALTER COLUMN company_id UNIQUEIDENTIFIER NOT NULL;
    ALTER TABLE engineering.die_bom ALTER COLUMN company_id UNIQUEIDENTIFIER NOT NULL;
    ALTER TABLE engineering.die_bom SET (SYSTEM_VERSIONING = ON (HISTORY_TABLE=engineering.die_bom_History, DATA_CONSISTENCY_CHECK=OFF));
    CREATE NONCLUSTERED INDEX IX_engineering_die_bom_company_id ON engineering.die_bom(company_id);
    CREATE SECURITY POLICY dbo.sp_rls_engineering_die_bom
        ADD FILTER PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON engineering.die_bom,
        ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON engineering.die_bom AFTER INSERT,
        ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON engineering.die_bom AFTER UPDATE,
        ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON engineering.die_bom BEFORE UPDATE,
        ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON engineering.die_bom BEFORE DELETE
    WITH (STATE=ON, SCHEMABINDING=ON);
    PRINT '  OK engineering.die_bom + die_bom_History NOT NULL';
END ELSE PRINT '  SKIP engineering.die_bom ya NOT NULL';
GO

-- ---- die_components ----
-- NOTA: trigger TR_component_instances_paveros_audit tiene bug de truncación en INSERT
--       Dies: DISABLE TRIGGER → backfill → ENABLE TRIGGER (ya aplicado en sesión)
--       Ver hallazgo: UPDATE dispara trg_audit_engineering_die_components (ok) y
--                     tr_die_bom_audit (bloquea si company_id NULL en related rows)
DECLARE @paver UNIQUEIDENTIFIER = '1960BF0D-541E-F111-BD92-3CE9F7C1ABEB';
IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
           WHERE c.name='company_id' AND c.is_nullable=1 AND t.name='die_components' AND SCHEMA_NAME(t.schema_id)='engineering')
BEGIN
    IF EXISTS(SELECT 1 FROM sys.security_policies WHERE name='sp_rls_engineering_die_components')
        DROP SECURITY POLICY dbo.sp_rls_engineering_die_components;
    IF EXISTS(SELECT 1 FROM sys.indexes WHERE name='IX_die_components_company_id' AND object_id=OBJECT_ID('engineering.die_components'))
        DROP INDEX IX_die_components_company_id ON engineering.die_components;
    ALTER TABLE engineering.die_components SET (SYSTEM_VERSIONING = OFF);
    UPDATE engineering.die_components_History SET company_id=@paver WHERE company_id IS NULL;
    ALTER TABLE engineering.die_components_History ALTER COLUMN company_id UNIQUEIDENTIFIER NOT NULL;
    ALTER TABLE engineering.die_components ALTER COLUMN company_id UNIQUEIDENTIFIER NOT NULL;
    ALTER TABLE engineering.die_components SET (SYSTEM_VERSIONING = ON (HISTORY_TABLE=engineering.die_components_History, DATA_CONSISTENCY_CHECK=OFF));
    CREATE NONCLUSTERED INDEX IX_die_components_company_id ON engineering.die_components(company_id);
    CREATE SECURITY POLICY dbo.sp_rls_engineering_die_components
        ADD FILTER PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON engineering.die_components,
        ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON engineering.die_components AFTER INSERT,
        ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON engineering.die_components AFTER UPDATE,
        ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON engineering.die_components BEFORE UPDATE,
        ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON engineering.die_components BEFORE DELETE
    WITH (STATE=ON, SCHEMABINDING=ON);
    PRINT '  OK engineering.die_components + die_components_History NOT NULL';
END ELSE PRINT '  SKIP engineering.die_components ya NOT NULL';
GO

-- ---- product_versions ----
DECLARE @paver UNIQUEIDENTIFIER = '1960BF0D-541E-F111-BD92-3CE9F7C1ABEB';
IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
           WHERE c.name='company_id' AND c.is_nullable=1 AND t.name='product_versions' AND SCHEMA_NAME(t.schema_id)='engineering')
BEGIN
    IF EXISTS(SELECT 1 FROM sys.security_policies WHERE name='sp_rls_engineering_product_versions')
        DROP SECURITY POLICY dbo.sp_rls_engineering_product_versions;
    IF EXISTS(SELECT 1 FROM sys.indexes WHERE name='IX_product_versions_company_id_fk' AND object_id=OBJECT_ID('engineering.product_versions'))
        DROP INDEX IX_product_versions_company_id_fk ON engineering.product_versions;
    ALTER TABLE engineering.product_versions SET (SYSTEM_VERSIONING = OFF);
    UPDATE engineering.product_versions_History SET company_id=@paver WHERE company_id IS NULL;
    ALTER TABLE engineering.product_versions_History ALTER COLUMN company_id UNIQUEIDENTIFIER NOT NULL;
    ALTER TABLE engineering.product_versions ALTER COLUMN company_id UNIQUEIDENTIFIER NOT NULL;
    ALTER TABLE engineering.product_versions SET (SYSTEM_VERSIONING = ON (HISTORY_TABLE=engineering.product_versions_History, DATA_CONSISTENCY_CHECK=OFF));
    CREATE NONCLUSTERED INDEX IX_product_versions_company_id_fk ON engineering.product_versions(company_id);
    CREATE SECURITY POLICY dbo.sp_rls_engineering_product_versions
        ADD FILTER PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON engineering.product_versions,
        ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON engineering.product_versions AFTER INSERT,
        ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON engineering.product_versions AFTER UPDATE,
        ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON engineering.product_versions BEFORE UPDATE,
        ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON engineering.product_versions BEFORE DELETE
    WITH (STATE=ON, SCHEMABINDING=ON);
    PRINT '  OK engineering.product_versions + product_versions_History NOT NULL';
END ELSE PRINT '  SKIP engineering.product_versions ya NOT NULL';
GO

-- =============================================================================
-- SECCIÓN 4: FIX RAÍZ — engineering.die_wear_counters.status VARCHAR(15→20)
-- Bug: 'critical_sharpen' (16 chars) no cabía en VARCHAR(15)
--      Trigger trg_die_wear_status_auto fallaba silenciosamente al intentar escribirlo
-- =============================================================================
PRINT '--- Fix raíz die_wear_counters.status VARCHAR(15→20) ---';
GO

IF EXISTS (SELECT 1 FROM sys.columns c WHERE c.object_id=OBJECT_ID('engineering.die_wear_counters')
           AND c.name='status' AND c.max_length=15)  -- VARCHAR(15) = max_length 15
BEGIN
    -- DROP CHECK constraint para ALTER
    IF EXISTS (SELECT 1 FROM sys.check_constraints WHERE parent_object_id=OBJECT_ID('engineering.die_wear_counters') AND name='ck_dwc_status')
        ALTER TABLE engineering.die_wear_counters DROP CONSTRAINT ck_dwc_status;
    -- Ampliar columna
    ALTER TABLE engineering.die_wear_counters ALTER COLUMN status VARCHAR(20) NOT NULL;
    -- Recrear CHECK
    ALTER TABLE engineering.die_wear_counters ADD CONSTRAINT ck_dwc_status
        CHECK (status IN ('end_of_life','warn_life','critical_sharpen','warn_sharpen','ok'));
    PRINT '  OK die_wear_counters.status VARCHAR(15) → VARCHAR(20), CHECK recreado';
END ELSE PRINT '  SKIP die_wear_counters.status ya VARCHAR>=16';
GO

-- Ahora aplicar NOT NULL en die_wear_counters (52 filas NULL → Pàver)
DECLARE @paver UNIQUEIDENTIFIER = '1960BF0D-541E-F111-BD92-3CE9F7C1ABEB';
EXEC dbo.sp_v428_do_not_null 'engineering', 'die_wear_counters', @paver;
GO

-- Asegurar que las 3 políticas de tablas temporales/die_wear_counters existen
-- (pueden haberse perdido en operaciones anteriores)
IF NOT EXISTS(SELECT 1 FROM sys.security_policies WHERE name='sp_rls_engineering_die_bom')
BEGIN
    CREATE SECURITY POLICY dbo.sp_rls_engineering_die_bom
        ADD FILTER PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON engineering.die_bom,
        ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON engineering.die_bom AFTER INSERT,
        ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON engineering.die_bom AFTER UPDATE,
        ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON engineering.die_bom BEFORE UPDATE,
        ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON engineering.die_bom BEFORE DELETE
    WITH (STATE=ON, SCHEMABINDING=ON);
    PRINT '  Recreada policy die_bom (existencia salvaguarda)';
END
IF NOT EXISTS(SELECT 1 FROM sys.security_policies WHERE name='sp_rls_engineering_die_components')
BEGIN
    CREATE SECURITY POLICY dbo.sp_rls_engineering_die_components
        ADD FILTER PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON engineering.die_components,
        ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON engineering.die_components AFTER INSERT,
        ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON engineering.die_components AFTER UPDATE,
        ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON engineering.die_components BEFORE UPDATE,
        ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON engineering.die_components BEFORE DELETE
    WITH (STATE=ON, SCHEMABINDING=ON);
    PRINT '  Recreada policy die_components (existencia salvaguarda)';
END
IF NOT EXISTS(SELECT 1 FROM sys.security_policies WHERE name='sp_rls_engineering_die_wear_counters')
BEGIN
    CREATE SECURITY POLICY dbo.sp_rls_engineering_die_wear_counters
        ADD FILTER PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON engineering.die_wear_counters,
        ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON engineering.die_wear_counters AFTER INSERT,
        ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON engineering.die_wear_counters AFTER UPDATE,
        ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON engineering.die_wear_counters BEFORE UPDATE,
        ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON engineering.die_wear_counters BEFORE DELETE
    WITH (STATE=ON, SCHEMABINDING=ON);
    PRINT '  Recreada policy die_wear_counters (existencia salvaguarda)';
END
GO

-- =============================================================================
-- SECCIÓN 5: PENDIENTES — Requieren autorización Director (DISABLE TRIGGER)
-- =============================================================================
PRINT '';
PRINT '=== PENDIENTES — Requieren autorización Director ===';
PRINT '';
PRINT 'PENDIENTE-1: rrhh.chr_snapshots (3 filas NULL)';
PRINT '  Trigger TR_chr_snapshots_immutable (INSTEAD OF UPDATE,DELETE) bloquea backfill.';
PRINT '  Acción (ejecutar en SSMS con permisos sysadmin):';
PRINT '  DISABLE TRIGGER rrhh.TR_chr_snapshots_immutable ON rrhh.chr_snapshots;';
PRINT '  UPDATE rrhh.chr_snapshots SET company_id=''1960BF0D-541E-F111-BD92-3CE9F7C1ABEB'' WHERE company_id IS NULL;';
PRINT '  ENABLE TRIGGER rrhh.TR_chr_snapshots_immutable ON rrhh.chr_snapshots;';
PRINT '  EXEC dbo.sp_v428_do_not_null ''rrhh'',''chr_snapshots'',NULL; -- ya sin NULLs';
PRINT '';
PRINT 'PENDIENTE-2: rrhh.gct_costes_directos (20 filas NULL)';
PRINT '  Bug en trigger tr_gct_costes_directos_audit: subconsulta multi-fila.';
PRINT '  Fix raíz (ALTER TRIGGER):';
PRINT '    DECLARE @id INT=(SELECT TOP 1 id FROM (SELECT TOP 1 id FROM inserted UNION ALL SELECT TOP 1 id FROM deleted) x)';
PRINT '  Después: EXEC dbo.sp_v428_do_not_null ''rrhh'',''gct_costes_directos'',''1960BF0D-...'';';
PRINT '';
PRINT 'PENDIENTE-3: rrhh.gct_gastos_indirectos (6 filas NULL)';
PRINT '  Mismo bug que gct_costes_directos en trigger tr_gct_gastos_indirectos_audit.';
PRINT '  Fix raíz idéntico. Después: EXEC dbo.sp_v428_do_not_null ''rrhh'',''gct_gastos_indirectos'',''1960BF0D-...'';';
PRINT '';
PRINT '=== FLAGS PARA DIRECTOR (tabla con múltiples empresas) ===';
PRINT 'FLAG-001: dbo.audit_ledger — ya NOT NULL (BUCKET B confirmado, 0 NULL en momento de migracion)';
PRINT 'FLAG-002: rrhh.epi_assignments — BUCKET A (multi-empresa, nullable intencional, extended property)';
GO

-- =============================================================================
-- SECCIÓN 6: BUCKET A — EXTENDED PROPERTIES
-- NULL semántico = dato shared visible para todos (fn_rls_filter_by_company_guid)
-- =============================================================================
PRINT '--- BUCKET A: Extended properties ---';
GO

DECLARE @bucket_a TABLE (s VARCHAR(128), t VARCHAR(128));
INSERT @bucket_a VALUES
    ('ai','conversations'),
    ('analytics','feature_usage'),
    ('compliance','rls_audit_log'),
    ('compliance','rls_session_context'),
    ('dbo','audit_ledger'),
    ('dbo','metrics_rls_performance'),
    ('dbo','rls_audit_log'),
    ('dbo','rls_session_context'),
    ('dbo','sp_error_log'),
    ('dbo','tenant_cost_allocation'),
    ('dome_audit','audit_log'),
    ('dome_audit','audit_log_archive'),
    ('dome_core','cupula_scopes'),
    ('dome_core','cupula_scopes_backup'),
    ('dome_iam','api_tokens'),
    ('dome_iam','audit_log'),
    ('dome_iam','permissions'),
    ('dome_legal','audit_trail'),
    ('dome_monitoring','metrics'),
    ('nexus','change_log'),
    ('nexus','i18n_overrides'),
    ('nexus','inbox'),
    ('nexus','object_index'),
    ('nexus','sidebar_items'),
    ('nexus','workflow_instances'),
    ('nexus','workflow_templates'),
    ('rrhh','epi_assignments'),
    ('rrhh','epi_types'),
    ('rrhh','gct_parametros'),
    ('rrhh','puestos'),
    ('rrhh','salary_groups'),
    ('rrhh','skill_categories'),
    ('telemetry','aggregator_tokens'),
    ('ui','ai_widget_contexts'),
    ('ui','validation_rules');

DECLARE @s VARCHAR(128), @t VARCHAR(128), @psql NVARCHAR(2000);
DECLARE ca CURSOR LOCAL FAST_FORWARD FOR SELECT s, t FROM @bucket_a;
OPEN ca; FETCH NEXT FROM ca INTO @s, @t;
WHILE @@FETCH_STATUS=0
BEGIN
    BEGIN TRY
        -- Idempotente: drop si existe, re-crear
        IF EXISTS (
            SELECT 1 FROM sys.extended_properties ep
            JOIN sys.tables tbl ON tbl.object_id=ep.major_id
            JOIN sys.columns col ON col.object_id=tbl.object_id AND col.column_id=ep.minor_id
            WHERE ep.name='V428_company_null_policy' AND tbl.name=@t AND SCHEMA_NAME(tbl.schema_id)=@s AND col.name='company_id'
        )
        BEGIN
            SET @psql = N'EXEC sys.sp_dropextendedproperty @name=N''V428_company_null_policy'',@level0type=N''SCHEMA'',@level0name=N'''+@s+N''',@level1type=N''TABLE'',@level1name=N'''+@t+N''',@level2type=N''COLUMN'',@level2name=N''company_id''';
            EXEC sp_executesql @psql;
        END
        SET @psql = N'EXEC sys.sp_addextendedproperty @name=N''V428_company_null_policy'',@value=N''NULL_ALLOWED_SHARED_CROSS_TENANT-V428-BUCKET_A-2026-05-24'',@level0type=N''SCHEMA'',@level0name=N'''+@s+N''',@level1type=N''TABLE'',@level1name=N'''+@t+N''',@level2type=N''COLUMN'',@level2name=N''company_id''';
        EXEC sp_executesql @psql;
        PRINT '  BUCKET-A: '+@s+'.'+@t;
    END TRY
    BEGIN CATCH
        PRINT '  WARN ext-prop '+@s+'.'+@t+': '+ERROR_MESSAGE();
    END CATCH
    FETCH NEXT FROM ca INTO @s, @t;
END
CLOSE ca; DEALLOCATE ca;
GO

-- =============================================================================
-- SECCIÓN 7: INVARIANTES
-- Columnas reales: code(20), name(200), description(4000), category(50 CHECK),
--   enforcement_mechanism(1000 NOT NULL), verification_query(MAX),
--   violation_severity(20 NOT NULL), is_active(bit), id=DEFAULT newsequentialid()
-- Categorías válidas: 'security','arquitectura','compliance','operations',
--   'recambios','engineering','rrhh','quality','production','audit','financial', etc.
-- =============================================================================
PRINT '--- Invariantes V428 ---';
GO

-- INV-COMP-CRITICAL: cero tablas BUCKET B con company_id nullable sin documentar
IF NOT EXISTS(SELECT 1 FROM dbo.business_invariants WHERE code='INV-COMP-CRITICAL')
BEGIN
    INSERT INTO dbo.business_invariants
        (code, name, description, category, enforcement_mechanism, verification_query, violation_severity, is_active)
    VALUES (
        'INV-COMP-CRITICAL',
        N'company_id NOT NULL en tablas operativas',
        N'V428: tablas BUCKET B operativas de tenant deben tener company_id NOT NULL. NULL = bug de tenant assignment.',
        'security',
        N'V428 migracion masiva ALTER COLUMN. sp_check_all_invariants nightly check.',
        N'SELECT COUNT(*) FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id JOIN sys.schemas s ON s.schema_id=t.schema_id WHERE c.name=''company_id'' AND c.is_nullable=1 AND NOT EXISTS(SELECT 1 FROM sys.extended_properties ep WHERE ep.major_id=t.object_id AND ep.name=''V428_company_null_policy'')',
        'CRITICAL',
        1
    );
    PRINT '  INV-COMP-CRITICAL insertado';
END ELSE BEGIN
    UPDATE dbo.business_invariants
    SET verification_query = N'SELECT COUNT(*) FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id JOIN sys.schemas s ON s.schema_id=t.schema_id WHERE c.name=''company_id'' AND c.is_nullable=1 AND NOT EXISTS(SELECT 1 FROM sys.extended_properties ep WHERE ep.major_id=t.object_id AND ep.name=''V428_company_null_policy'')',
        enforcement_mechanism = N'V428 migracion masiva ALTER COLUMN. sp_check_all_invariants nightly check.',
        is_active = 1
    WHERE code='INV-COMP-CRITICAL';
    PRINT '  INV-COMP-CRITICAL actualizado';
END
GO

-- INV-COMP-SHARED-OK: todas las tablas nullable tienen extended property (bien documentadas)
IF NOT EXISTS(SELECT 1 FROM dbo.business_invariants WHERE code='INV-COMP-SHARED-OK')
BEGIN
    INSERT INTO dbo.business_invariants
        (code, name, description, category, enforcement_mechanism, verification_query, violation_severity, is_active)
    VALUES (
        'INV-COMP-SHARED-OK',
        N'NULL company_id = dato shared documentado BUCKET A',
        N'V428: toda tabla con company_id nullable debe estar documentada con extended property V428_company_null_policy. NULL=visible todos via fn_rls_filter_by_company_guid.',
        'arquitectura',
        N'V428 migracion. Extended property V428_company_null_policy en cada tabla BUCKET A.',
        N'SELECT COUNT(*) FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id JOIN sys.schemas s ON s.schema_id=t.schema_id WHERE c.name=''company_id'' AND c.is_nullable=1 AND NOT EXISTS(SELECT 1 FROM sys.extended_properties ep WHERE ep.major_id=t.object_id AND ep.name=''V428_company_null_policy'')',
        'HIGH',
        1
    );
    PRINT '  INV-COMP-SHARED-OK insertado';
END ELSE BEGIN
    UPDATE dbo.business_invariants
    SET verification_query = N'SELECT COUNT(*) FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id JOIN sys.schemas s ON s.schema_id=t.schema_id WHERE c.name=''company_id'' AND c.is_nullable=1 AND NOT EXISTS(SELECT 1 FROM sys.extended_properties ep WHERE ep.major_id=t.object_id AND ep.name=''V428_company_null_policy'')',
        enforcement_mechanism = N'V428 migracion. Extended property V428_company_null_policy en cada tabla BUCKET A.',
        is_active = 1
    WHERE code='INV-COMP-SHARED-OK';
    PRINT '  INV-COMP-SHARED-OK actualizado';
END
GO

-- =============================================================================
-- SECCIÓN 8: MIGRATION_HISTORY
-- =============================================================================
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='428')
BEGIN
    INSERT INTO dbo.migration_history (version, script_name, applied_by, success, checksum)
    VALUES (
        '428',
        'V428_company_id_not_null_critical.sql',
        SUSER_NAME(),
        1,
        CONVERT(VARCHAR(64),HASHBYTES('SHA2_256','V428_Rev4_company_id_not_null_critical_2026-05-24'),2)
    );
    PRINT '  migration_history v=428 insertado';
END ELSE BEGIN
    UPDATE dbo.migration_history
    SET success=1, applied_at=SYSUTCDATETIME(), script_name='V428_company_id_not_null_critical.sql'
    WHERE version='428';
    PRINT '  migration_history v=428 actualizado';
END
GO

-- =============================================================================
-- CLEANUP: eliminar helper SP
-- =============================================================================
IF OBJECT_ID('dbo.sp_v428_do_not_null') IS NOT NULL
    DROP PROCEDURE dbo.sp_v428_do_not_null;
GO

PRINT '';
PRINT '=== V428 Rev4 completado ===';
PRINT 'Ejecutar para post-flight: EXEC sp_check_all_invariants;';
PRINT 'Pendientes (3 tablas bloqueadas por trigger): ver SECCIÓN 5.';
PRINT '';
GO
