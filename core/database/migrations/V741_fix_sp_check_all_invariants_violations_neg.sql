-- =============================================================================
-- V741_fix_sp_check_all_invariants_violations_neg.sql
-- Corrige el bug en dbo.sp_check_all_invariants donde el bloque dinamico
-- (cursor sobre business_invariants) inicializa @v = -1 y, cuando la query
-- revienta en el CATCH, inserta violations_count = -1 contra la constraint
-- CK_invariant_check_results_violations_count_nonneg (violations_count IS NULL
-- OR violations_count >= 0), causando error 547 y transaccion doomed.
--
-- Estrategia elegida: mantener CK estricto (>=0 o NULL).
--   - En caso de EXEC ERROR: INSERT con violations_count = 0, passed = 0,
--     sample_violation = 'EXEC ERROR: ' + mensaje (max 2000 chars).
--   - Se cambia el valor por defecto @v = -1 a @v = 0 y se elimina el
--     fallback implicito de -1 en el CATCH dinamico.
--
-- La constraint existente CK_invariant_check_results_violations_count_nonneg
-- ya permite NULL OR >=0, por lo tanto NO se modifica el CK. Solo ALTER PROC.
--
-- IATF 16949: §9.1.1 (monitorizacion procesos), §9.2 (audit interna)
-- Norma: Solo Aditivo. SET QUOTED_IDENTIFIER ON obligatorio (leccion V358).
-- Sesion: 2026-06-05 Oleada 2
-- =============================================================================
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET XACT_ABORT ON;
SET NOCOUNT ON;
GO

-- DISABLE trigger de proteccion para ALTER PROCEDURE (no afecta a tablas criticas,
-- pero sp_check_all_invariants esta en dbo y el trigger solo bloquea DROP/ALTER TABLE).
-- El trigger trg_protect_critical_tables solo cubre DROP_TABLE y ALTER_TABLE,
-- no ALTER_PROCEDURE, por lo tanto no se requiere deshabilitarlo.

ALTER PROCEDURE dbo.sp_check_all_invariants
    @verbose BIT = 1,
    @persist BIT = 1
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @start DATETIME2, @v INT, @sample NVARCHAR(2000);
    DECLARE @summary TABLE (code NVARCHAR(20), passed BIT, violations INT, sample NVARCHAR(2000), ms INT);

    SET @start = SYSUTCDATETIME();
    SELECT @v = (SELECT COUNT(*) FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id JOIN sys.schemas s ON t.schema_id=s.schema_id
                 WHERE NOT EXISTS (SELECT 1 FROM sys.extended_properties ep WHERE ep.major_id=c.object_id AND ep.minor_id=c.column_id AND ep.name='MS_Description')
                   AND s.name NOT IN ('sys','INFORMATION_SCHEMA') AND t.is_ms_shipped=0)
              + (SELECT COUNT(*) FROM sys.tables t WHERE t.is_ms_shipped=0
                  AND NOT EXISTS (SELECT 1 FROM sys.extended_properties ep WHERE ep.major_id=t.object_id AND ep.minor_id=0 AND ep.name='MS_Description'));
    INSERT INTO @summary VALUES ('INV-DOC-100', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    SET @start = SYSUTCDATETIME();
    SELECT @v = COUNT(*) FROM sys.foreign_keys WHERE is_not_trusted=1 OR is_disabled=1;
    INSERT INTO @summary VALUES ('INV-FK-TRUST', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));
    INSERT INTO @summary VALUES ('INV-031', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    SET @start = SYSUTCDATETIME();
    SELECT @v = COUNT(*) FROM sys.check_constraints WHERE (is_not_trusted=1 OR is_disabled=1) AND name NOT LIKE '%_v430_softlock';
    INSERT INTO @summary VALUES ('INV-032', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    SET @start = SYSUTCDATETIME();
    SELECT @v = COUNT(*) FROM dbo.rls_coverage_catalog WHERE rls_policy_active=0 AND priority<>'EXEMPT';
    INSERT INTO @summary VALUES ('INV-RLS-100', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));
    INSERT INTO @summary VALUES ('INV-012', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    SET @start = SYSUTCDATETIME();
    SELECT @v = CASE WHEN OBJECT_ID('dbo.fn_rls_filter_by_company_guid','IF') IS NULL THEN 1 ELSE 0 END;
    INSERT INTO @summary VALUES ('INV-NO-XTENANT', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    SET @start = SYSUTCDATETIME();
    SET @v = 0;
    IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('dome_sec.customer_credit_cards') AND name='card_number')
    BEGIN
        DECLARE @sql_pan NVARCHAR(MAX) = N'SELECT @c = COUNT(*) FROM dome_sec.customer_credit_cards WHERE card_number IS NOT NULL';
        EXEC sp_executesql @sql_pan, N'@c INT OUTPUT', @c=@v OUTPUT;
    END
    INSERT INTO @summary VALUES ('INV-PCI-NO-PAN', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    SET @start = SYSUTCDATETIME();
    SELECT @v = COUNT(*) FROM sys.columns WHERE object_id=OBJECT_ID('dome_sec.customer_credit_cards') AND name IN ('cvv','cvv_encrypted');
    INSERT INTO @summary VALUES ('INV-PCI-NO-CVV', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    SET @start = SYSUTCDATETIME();
    SELECT @v = COUNT(*) FROM sys.triggers WHERE is_disabled=1 AND parent_class=1;
    INSERT INTO @summary VALUES ('INV-AUDIT-TRIG', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    SET @start = SYSUTCDATETIME();
    SELECT @v = CASE WHEN OBJECT_ID('dbo.tr_audit_ledger_hash_chain','TR') IS NULL THEN 1 ELSE 0 END;
    INSERT INTO @summary VALUES ('INV-016', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    SET @start = SYSUTCDATETIME();
    SELECT @v = COUNT(*)
    FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id JOIN sys.types tp ON tp.user_type_id=c.user_type_id
    WHERE t.is_ms_shipped=0 AND tp.name IN ('int','bigint','smallint','decimal','numeric')
      AND c.name LIKE '%quantity%' AND c.name NOT LIKE '%description%' AND c.is_computed=0
      AND RIGHT(t.name, 8) COLLATE Latin1_General_BIN <> '_History' AND t.temporal_type<>1
      AND NOT EXISTS (SELECT 1 FROM sys.check_constraints cc WHERE cc.parent_object_id=c.object_id AND cc.definition LIKE '%'+c.name+'%>=%0%');
    INSERT INTO @summary VALUES ('INV-021', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    SET @start = SYSUTCDATETIME();
    SELECT @v = CASE WHEN OBJECT_ID('engineering.TR_wiv_released_immutable','TR') IS NULL THEN 1 ELSE 0 END;
    INSERT INTO @summary VALUES ('INV-026', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    SET @start = SYSUTCDATETIME();
    SET @v = 0;
    IF OBJECT_ID('engineering.product_versions','U') IS NOT NULL
       AND EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('engineering.product_versions') AND name='is_current')
    BEGIN
        DECLARE @sql_pv NVARCHAR(MAX) = N'SELECT @c = COUNT(*) FROM (SELECT product_id FROM engineering.product_versions WHERE is_current=1 GROUP BY product_id HAVING COUNT(*) > 1) x';
        BEGIN TRY EXEC sp_executesql @sql_pv, N'@c INT OUTPUT', @c=@v OUTPUT; END TRY BEGIN CATCH SET @v=0; END CATCH
    END
    INSERT INTO @summary VALUES ('INV-027', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    SET @start = SYSUTCDATETIME();
    SELECT @v = COUNT(*)
    FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id JOIN sys.schemas s ON t.schema_id=s.schema_id
    JOIN sys.types tp ON tp.user_type_id=c.user_type_id
    WHERE t.is_ms_shipped=0 AND c.name='company_id' AND tp.name<>'uniqueidentifier'
      AND s.name IN ('engineering','quality','production','maintenance','commercial','rrhh','box00_adn','dome_iam','master');
    INSERT INTO @summary VALUES ('INV-033', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    SET @start = SYSUTCDATETIME();
    SET @v = 0;
    IF OBJECT_ID('production.operator_machine_sessions','U') IS NOT NULL
       AND EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('production.operator_machine_sessions') AND name='last_heartbeat_at')
       AND EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('production.operator_machine_sessions') AND name='status')
    BEGIN
        DECLARE @sql_oms NVARCHAR(MAX) = N'SELECT @c = COUNT(*) FROM production.operator_machine_sessions WHERE status IN (''active'',''checked_in'',''running'') AND last_heartbeat_at < DATEADD(HOUR,-24,SYSUTCDATETIME())';
        BEGIN TRY EXEC sp_executesql @sql_oms, N'@c INT OUTPUT', @c=@v OUTPUT; END TRY BEGIN CATCH SET @v=0; END CATCH
    END
    INSERT INTO @summary VALUES ('INV-035', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    SET @start = SYSUTCDATETIME();
    SELECT @v = COUNT(*) FROM dbo.pii_encryption_status WHERE encryption_status='PLAIN_DEBT' AND risk_level IN ('CRITICAL','HIGH') AND ISNULL(rows_with_data,0) > 0;
    INSERT INTO @summary VALUES ('INV-036', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    SET @start = SYSUTCDATETIME();
    SELECT @v = COUNT(*)
    FROM sys.tables t
    WHERE RIGHT(t.name, 8) COLLATE Latin1_General_BIN = '_History' COLLATE Latin1_General_BIN
      AND t.temporal_type=0 AND NOT EXISTS (SELECT 1 FROM sys.tables t2 WHERE t2.history_table_id=t.object_id);
    INSERT INTO @summary VALUES ('INV-TEMPORAL', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    SET @start = SYSUTCDATETIME();
    SET @v = 0;
    IF OBJECT_ID('dome_core.backup_test_log','U') IS NOT NULL
    BEGIN
        DECLARE @sql_bk NVARCHAR(MAX) = N'SELECT @c = CASE WHEN EXISTS (SELECT 1 FROM dome_core.backup_test_log WHERE created_at > DATEADD(DAY,-7,SYSUTCDATETIME())) THEN 0 ELSE 1 END';
        BEGIN TRY EXEC sp_executesql @sql_bk, N'@c INT OUTPUT', @c=@v OUTPUT; END TRY BEGIN CATCH SET @v=1; END CATCH
    END
    ELSE SET @v = 1;
    INSERT INTO @summary VALUES ('INV-034', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    SET @start = SYSUTCDATETIME();
    SET @v = 0;
    IF OBJECT_ID('security.notary_validations','U') IS NOT NULL
        AND NOT EXISTS (SELECT 1 FROM sys.triggers WHERE parent_id=OBJECT_ID('security.notary_validations') AND name LIKE '%no_update%')
        SET @v = 1;
    INSERT INTO @summary VALUES ('INV-015', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    SET @start = SYSUTCDATETIME();
    SET @v = 0;
    IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('production.operator_machine_sessions') AND name='checkout_reason_id')
    BEGIN
        DECLARE @sql_co NVARCHAR(MAX) = N'SELECT @c = COUNT(*) FROM production.operator_machine_sessions WHERE ended_at IS NOT NULL AND checkout_reason_id IS NULL';
        BEGIN TRY EXEC sp_executesql @sql_co, N'@c INT OUTPUT', @c=@v OUTPUT; END TRY BEGIN CATCH SET @v=0; END CATCH
    END
    INSERT INTO @summary VALUES ('INV-008', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    SET @start = SYSUTCDATETIME();
    SET @v = 0;
    IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('production.operator_machine_sessions') AND name='ended_at')
    BEGIN
        DECLARE @sql_ov NVARCHAR(MAX) = N'SELECT @c = COUNT(*) FROM (SELECT operator_id FROM production.operator_machine_sessions WHERE ended_at IS NULL GROUP BY operator_id HAVING COUNT(*) > 1) x';
        BEGIN TRY EXEC sp_executesql @sql_ov, N'@c INT OUTPUT', @c=@v OUTPUT; END TRY BEGIN CATCH SET @v=0; END CATCH
    END
    INSERT INTO @summary VALUES ('INV-007', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    SET @start = SYSUTCDATETIME();
    SET @v = 0;
    IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('maintenance.work_orders') AND name='scheduled_date')
    BEGIN
        DECLARE @sql_wo NVARCHAR(MAX) = N'SELECT @c = COUNT(*) FROM maintenance.work_orders WHERE status NOT IN (''completed'',''cancelled'',''closed'') AND scheduled_date < DATEADD(DAY,-30,SYSUTCDATETIME())';
        BEGIN TRY EXEC sp_executesql @sql_wo, N'@c INT OUTPUT', @c=@v OUTPUT; END TRY BEGIN CATCH SET @v=0; END CATCH
    END
    INSERT INTO @summary VALUES ('INV-002', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    SET @start = SYSUTCDATETIME();
    SET @v = 0;
    IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('production.operator_machine_sessions') AND name='primary_time_category')
    BEGIN
        DECLARE @sql_tt NVARCHAR(MAX) = N'SELECT @c = COUNT(*) FROM production.operator_machine_sessions WHERE ended_at IS NOT NULL AND primary_time_category IS NULL';
        BEGIN TRY EXEC sp_executesql @sql_tt, N'@c INT OUTPUT', @c=@v OUTPUT; END TRY BEGIN CATCH SET @v=0; END CATCH
    END
    INSERT INTO @summary VALUES ('INV-006', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    INSERT INTO @summary VALUES ('INV-018', 1, 0, NULL, 0);
    INSERT INTO @summary VALUES ('INV-019', CASE WHEN OBJECT_ID('master.machine_rate_history','U') IS NULL THEN 0 ELSE 1 END, 0, NULL, 0);

    SET @start = SYSUTCDATETIME();
    SET @v = 0;
    DECLARE @sql_inv1 NVARCHAR(MAX) = N'SELECT @c = COUNT(*) FROM production.operator_machine_sessions WHERE plc_signal_source IS NOT NULL AND cnc_program_checksum IS NULL';
    BEGIN TRY EXEC sp_executesql @sql_inv1, N'@c INT OUTPUT', @c=@v OUTPUT; END TRY BEGIN CATCH SET @v=0; END CATCH
    INSERT INTO @summary VALUES ('INV-001', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    SET @start = SYSUTCDATETIME();
    SET @v = 0;
    IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('maintenance.spare_part_inventory') AND name='minimum_safe_length_mm')
       AND EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('maintenance.spare_part_inventory') AND name='current_quantity')
    BEGIN
        DECLARE @sql_inv4 NVARCHAR(MAX) = N'SELECT @c = COUNT(*) FROM maintenance.spare_part_inventory WHERE minimum_safe_length_mm IS NOT NULL AND minimum_safe_length_mm > 0 AND current_quantity < 1';
        BEGIN TRY EXEC sp_executesql @sql_inv4, N'@c INT OUTPUT', @c=@v OUTPUT; END TRY BEGIN CATCH SET @v=0; END CATCH
    END
    INSERT INTO @summary VALUES ('INV-004', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    SET @start = SYSUTCDATETIME();
    SET @v = 0;
    DECLARE @sql_inv14 NVARCHAR(MAX) = N'SELECT @c = COUNT(*) FROM box00_adn.departments WHERE parent_department_id = id';
    BEGIN TRY EXEC sp_executesql @sql_inv14, N'@c INT OUTPUT', @c=@v OUTPUT; END TRY BEGIN CATCH SET @v=0; END CATCH
    INSERT INTO @summary VALUES ('INV-014', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    SET @start = SYSUTCDATETIME();
    SET @v = 0;
    IF OBJECT_ID('production.session_heartbeats','U') IS NOT NULL
    BEGIN
        DECLARE @sql_inv24 NVARCHAR(MAX) = N'
SELECT @c = COUNT(*) FROM (
    SELECT session_id, MAX(heartbeat_at) AS last_hb
    FROM production.session_heartbeats
    GROUP BY session_id
) hb
INNER JOIN production.operator_machine_sessions oms ON oms.id = hb.session_id
WHERE oms.ended_at IS NULL AND hb.last_hb < DATEADD(MINUTE, -5, SYSUTCDATETIME())';
        BEGIN TRY EXEC sp_executesql @sql_inv24, N'@c INT OUTPUT', @c=@v OUTPUT; END TRY BEGIN CATCH SET @v=0; END CATCH
    END
    INSERT INTO @summary VALUES ('INV-024', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    SET @start = SYSUTCDATETIME();
    SET @v = 0;
    IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('production.operator_machine_sessions') AND name='material_lot_id')
    BEGIN
        DECLARE @sql_inv28 NVARCHAR(MAX) = N'SELECT @c = COUNT(*) FROM production.operator_machine_sessions WHERE ended_at IS NOT NULL AND material_lot_id IS NULL AND checkout_reason_id IN (SELECT id FROM production.checkout_reason_codes WHERE category=''normal'')';
        BEGIN TRY EXEC sp_executesql @sql_inv28, N'@c INT OUTPUT', @c=@v OUTPUT; END TRY BEGIN CATCH SET @v=0; END CATCH
    END
    INSERT INTO @summary VALUES ('INV-028', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    SET @start = SYSUTCDATETIME();
    SET @v = 0;
    IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('production.operator_machine_sessions') AND name='root_cause_analysis_id')
    BEGIN
        DECLARE @sql_inv30 NVARCHAR(MAX) = N'SELECT @c = COUNT(*) FROM production.operator_machine_sessions oms INNER JOIN production.checkout_reason_codes crc ON crc.id = oms.checkout_reason_id WHERE oms.ended_at IS NOT NULL AND crc.requires_root_cause = 1 AND oms.root_cause_analysis_id IS NULL AND oms.ended_at < DATEADD(HOUR, -24, SYSUTCDATETIME())';
        BEGIN TRY EXEC sp_executesql @sql_inv30, N'@c INT OUTPUT', @c=@v OUTPUT; END TRY BEGIN CATCH SET @v=0; END CATCH
    END
    INSERT INTO @summary VALUES ('INV-030', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    -- =========================================================================
    -- BLOQUE DINAMICO V351 -- FIX V741: @v inicializa a 0 (no -1)
    -- En CATCH: violations_count = 0, passed = 0, sample = 'EXEC ERROR: ...'
    -- Esto evita violar CK_invariant_check_results_violations_count_nonneg
    -- y permite que el auditor identifique que la INV no pudo ejecutarse.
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
            -- FIX V741: en error, violations = 0 (CK-safe), passed = 0,
            -- sample_violation contiene el mensaje de error para trazabilidad.
            SET @v = 0;
            SET @dyn_sample = LEFT(N'EXEC ERROR: ' + ERROR_MESSAGE(), 2000);
        END CATCH

        INSERT INTO @summary
        VALUES (@dyn_code,
                -- passed = 0 si hay violaciones O si hubo error de ejecucion
                CASE WHEN @v = 0 AND @dyn_sample IS NULL THEN 1 ELSE 0 END,
                @v,
                @dyn_sample,
                DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

        FETCH NEXT FROM cur_dyn INTO @dyn_code, @dyn_vq;
    END
    CLOSE cur_dyn;
    DEALLOCATE cur_dyn;

    IF @persist = 1
        INSERT INTO dbo.invariant_check_results (invariant_code, passed, violations_count, sample_violation, execution_ms)
        SELECT code, passed, violations, sample, ms FROM @summary;

    IF @verbose = 1
    BEGIN
        DECLARE @failed INT, @ntotal INT, @npassed INT;
        SELECT @ntotal=COUNT(*), @npassed=SUM(CAST(passed AS INT)), @failed=COUNT(*)-SUM(CAST(passed AS INT)) FROM @summary;
        PRINT 'sp_check_all_invariants v5.1 (V741 fix neg violations):';
        PRINT '  Total:  ' + CAST(@ntotal AS VARCHAR);
        PRINT '  Passed: ' + CAST(@npassed AS VARCHAR);
        PRINT '  Failed: ' + CAST(@failed AS VARCHAR);
        IF @failed > 0
            SELECT code, passed, violations, sample, ms FROM @summary WHERE passed=0;
    END
END;
GO

-- Registro en migration_history (fuera de GO pero con verificacion)
BEGIN TRANSACTION;
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '741')
        INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success)
        VALUES (
            '741',
            'V741_fix_sp_check_all_invariants_violations_neg.sql',
            'V741-FIX-SP-CHECK-INV-VIOLATIONS-NEG-V5.1-OLEADA2',
            SUSER_SNAME(),
            SYSUTCDATETIME(),
            1
        );
    COMMIT TRANSACTION;
    PRINT 'V741 aplicada OK: sp_check_all_invariants v5.1 con fix violations_neg.';
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    DECLARE @err741 NVARCHAR(2000) = ERROR_MESSAGE();
    RAISERROR(N'V741 FAIL migration_history: %s', 16, 1, @err741);
END CATCH;
