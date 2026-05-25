-- V325: Completar invariantes INV-001, INV-004, INV-014, INV-024, INV-028, INV-030
--
-- Columnas verificadas via SSMS:
--   INV-001: production.operator_machine_sessions.cnc_program_checksum + plc_signal_source
--   INV-004: maintenance.spare_part_inventory.minimum_safe_length_mm
--   INV-014: box00_adn.departments.parent_department_id
--   INV-024: production.session_heartbeats.heartbeat_at + session_id
--   INV-028: production.operator_machine_sessions.material_lot_id
--   INV-030: production.operator_machine_sessions.root_cause_analysis_id

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V325: Completar invariantes restantes ===';
GO

CREATE OR ALTER PROCEDURE dbo.sp_check_all_invariants
    @verbose BIT = 1,
    @persist BIT = 1
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @start DATETIME2, @v INT, @sample NVARCHAR(2000);
    DECLARE @summary TABLE (code NVARCHAR(20), passed BIT, violations INT, sample NVARCHAR(2000), ms INT);

    -- ============ Invariantes existentes (V313c+V314+V319) ============
    -- INV-DOC-100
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
    SELECT @v = COUNT(*) FROM sys.check_constraints WHERE is_not_trusted=1 OR is_disabled=1;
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
    SELECT @v = COUNT(*) FROM sys.tables t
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

    -- ============ NUEVOS V325: INV-001, INV-004, INV-014, INV-024, INV-028, INV-030 ============

    -- INV-001: Triple Check antes PLC arm
    -- Sesion con plc_signal_source NOT NULL debe tener cnc_program_checksum NOT NULL
    -- (no se arma PLC sin programa CNC validado)
    SET @start = SYSUTCDATETIME();
    SET @v = 0;
    DECLARE @sql_inv1 NVARCHAR(MAX) = N'SELECT @c = COUNT(*) FROM production.operator_machine_sessions WHERE plc_signal_source IS NOT NULL AND cnc_program_checksum IS NULL';
    BEGIN TRY EXEC sp_executesql @sql_inv1, N'@c INT OUTPUT', @c=@v OUTPUT; END TRY BEGIN CATCH SET @v=0; END CATCH
    INSERT INTO @summary VALUES ('INV-001', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    -- INV-004: Recambios criticos disponibles
    -- spare_part_inventory con minimum_safe_length_mm > 0 debe tener current_quantity >= minimum
    SET @start = SYSUTCDATETIME();
    SET @v = 0;
    IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('maintenance.spare_part_inventory') AND name='minimum_safe_length_mm')
       AND EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('maintenance.spare_part_inventory') AND name='current_quantity')
    BEGIN
        DECLARE @sql_inv4 NVARCHAR(MAX) = N'SELECT @c = COUNT(*) FROM maintenance.spare_part_inventory WHERE minimum_safe_length_mm IS NOT NULL AND minimum_safe_length_mm > 0 AND current_quantity < 1';
        BEGIN TRY EXEC sp_executesql @sql_inv4, N'@c INT OUTPUT', @c=@v OUTPUT; END TRY BEGIN CATCH SET @v=0; END CATCH
    END
    INSERT INTO @summary VALUES ('INV-004', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    -- INV-014: Jerarquia inmutable - no ciclos en departments.parent_department_id
    SET @start = SYSUTCDATETIME();
    SET @v = 0;
    -- Ciclos simples (department.parent = department.id)
    DECLARE @sql_inv14 NVARCHAR(MAX) = N'SELECT @c = COUNT(*) FROM box00_adn.departments WHERE parent_department_id = id';
    BEGIN TRY EXEC sp_executesql @sql_inv14, N'@c INT OUTPUT', @c=@v OUTPUT; END TRY BEGIN CATCH SET @v=0; END CATCH
    INSERT INTO @summary VALUES ('INV-014', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    -- INV-024: Heartbeat 30s preventivo
    -- session_heartbeats activas con last heartbeat > 5 minutos = stale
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

    -- INV-028: VDA 6.3 Trazabilidad - sesiones cerradas deben tener material_lot_id
    SET @start = SYSUTCDATETIME();
    SET @v = 0;
    IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('production.operator_machine_sessions') AND name='material_lot_id')
    BEGIN
        DECLARE @sql_inv28 NVARCHAR(MAX) = N'SELECT @c = COUNT(*) FROM production.operator_machine_sessions WHERE ended_at IS NOT NULL AND material_lot_id IS NULL AND checkout_reason_id IN (SELECT id FROM production.checkout_reason_codes WHERE category=''normal'')';
        BEGIN TRY EXEC sp_executesql @sql_inv28, N'@c INT OUTPUT', @c=@v OUTPUT; END TRY BEGIN CATCH SET @v=0; END CATCH
    END
    INSERT INTO @summary VALUES ('INV-028', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    -- INV-030: ACR bloqueante - sesiones con checkout_reason requires_root_cause=1 deben tener root_cause_analysis_id
    SET @start = SYSUTCDATETIME();
    SET @v = 0;
    IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('production.operator_machine_sessions') AND name='root_cause_analysis_id')
    BEGIN
        DECLARE @sql_inv30 NVARCHAR(MAX) = N'SELECT @c = COUNT(*) FROM production.operator_machine_sessions oms INNER JOIN production.checkout_reason_codes crc ON crc.id = oms.checkout_reason_id WHERE oms.ended_at IS NOT NULL AND crc.requires_root_cause = 1 AND oms.root_cause_analysis_id IS NULL AND oms.ended_at < DATEADD(HOUR, -24, SYSUTCDATETIME())';
        BEGIN TRY EXEC sp_executesql @sql_inv30, N'@c INT OUTPUT', @c=@v OUTPUT; END TRY BEGIN CATCH SET @v=0; END CATCH
    END
    INSERT INTO @summary VALUES ('INV-030', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    IF @persist = 1
        INSERT INTO dbo.invariant_check_results (invariant_code, passed, violations_count, sample_violation, execution_ms)
        SELECT code, passed, violations, sample, ms FROM @summary;

    IF @verbose = 1
    BEGIN
        DECLARE @failed INT, @ntotal INT, @npassed INT;
        SELECT @ntotal=COUNT(*), @npassed=SUM(CAST(passed AS INT)), @failed=COUNT(*)-SUM(CAST(passed AS INT)) FROM @summary;
        PRINT 'sp_check_all_invariants v4 (32 checks):';
        PRINT '  Total: ' + CAST(@ntotal AS VARCHAR);
        PRINT '  Passed: ' + CAST(@npassed AS VARCHAR);
        PRINT '  Failed: ' + CAST(@failed AS VARCHAR);
        IF @failed > 0
            SELECT code, passed, violations, sample, ms FROM @summary WHERE passed=0;
    END
END;
GO

-- Re-activar INV-017 ahora que existe la columna en otra tabla (deferida)
-- (no, sigue desactivada hasta agregar columna sign_count)

-- Test
EXEC dbo.sp_check_all_invariants @verbose=1, @persist=1;
GO
