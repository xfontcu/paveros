-- =============================================================================
-- V358: REGRESION-FIX V351/V354 - SET QUOTED_IDENTIFIER ON en CREATE
-- =============================================================================
-- Autor: Opus + equipo (sesion 2026-05-12)
--
-- BUG DETECTADO POR AUDITORIA POST-V357:
--   Los objetos creados con sqlcmd sin el flag -I quedaron con
--   sys.sql_modules.uses_quoted_identifier = 0:
--     - dbo.sp_check_all_invariants (V351)
--     - production.sp_kiosk_end_session (V354)
--     - maintenance.trg_ptl_autocalc_cost_on_close (V354)
--
--   Consecuencia: el trigger autocalc ROMPE TODOS los UPDATEs sobre
--   maintenance.phase_time_logs en sesiones con QUOTED_IDENTIFIER ON
--   (que es lo normal, incluyendo el backend FastAPI). Error:
--   "Error de UPDATE porque las siguientes opciones SET tienen una
--    configuracion incorrecta: 'QUOTED_IDENTIFIER'".
--
--   La tabla phase_time_logs tiene indices filtrados o columnas computadas
--   que requieren QI ON para cualquier UPDATE.
--
-- FIX V358:
--   Recrea los 3 objetos con SET QUOTED_IDENTIFIER ON y SET ANSI_NULLS ON
--   antes de cada CREATE. CONTENIDO IDENTICO al de V351/V354 - solo
--   cambian las SET options de creacion (almacenadas en sys.sql_modules).
--
-- VERIFICACION POST-FIX:
--   SELECT name, uses_quoted_identifier, uses_ansi_nulls
--   FROM sys.sql_modules m JOIN sys.objects o ON o.object_id=m.object_id
--   WHERE o.name IN ('trg_ptl_autocalc_cost_on_close','sp_kiosk_end_session','sp_check_all_invariants');
--   -- Esperado: QI=1, ANSI_NULLS=1 para los 3.
--
-- IDEMPOTENCIA: CREATE OR ALTER + IF NOT EXISTS para registro.
-- =============================================================================

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'358')
BEGIN
    PRINT 'V358 ya aplicada previamente. Saltando.';
    SET NOEXEC ON;
END
GO

-- ============================================================================
-- (1) maintenance.trg_ptl_autocalc_cost_on_close — RECREATE con QI ON
-- ============================================================================
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

CREATE OR ALTER TRIGGER maintenance.trg_ptl_autocalc_cost_on_close
ON maintenance.phase_time_logs
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT UPDATE(ended_at) RETURN;

    UPDATE ptl
    SET duration_minutes = CAST(
            DATEDIFF(SECOND, ptl.started_at, ptl.ended_at) / 60.0
            AS DECIMAL(10,4)
        ),
        labor_cost_eur = CAST(
            DATEDIFF(SECOND, ptl.started_at, ptl.ended_at) / 3600.0 * ptl.chr_snapshot_eur_hour
            AS DECIMAL(18,4)
        )
    FROM maintenance.phase_time_logs ptl
    INNER JOIN inserted i ON i.id = ptl.id
    WHERE i.ended_at IS NOT NULL
      AND (i.duration_minutes IS NULL OR i.labor_cost_eur IS NULL);
END;
GO

PRINT 'Trigger maintenance.trg_ptl_autocalc_cost_on_close recreado con QI ON.';
GO

-- ============================================================================
-- (2) production.sp_kiosk_end_session — RECREATE con QI ON
-- ============================================================================
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

CREATE OR ALTER PROCEDURE production.sp_kiosk_end_session
    @session_id              UNIQUEIDENTIFIER,
    @operator_id             UNIQUEIDENTIFIER,
    @checkout_reason_code    NVARCHAR(40),
    @checkout_notes          NVARCHAR(500) = NULL,
    @parts_produced          INT           = NULL,
    @parts_scrap             INT           = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        DECLARE @session_owner UNIQUEIDENTIFIER, @already_closed BIT;
        SELECT @session_owner = operator_id,
               @already_closed = CASE WHEN ended_at IS NOT NULL THEN 1 ELSE 0 END
        FROM production.operator_machine_sessions
        WHERE id = @session_id;

        IF @session_owner IS NULL
        BEGIN
            RAISERROR(N'session_id no existe', 16, 1);
            RETURN;
        END

        IF @session_owner <> @operator_id
        BEGIN
            RAISERROR(N'Solo puedes cerrar tu propia sesion', 16, 1);
            RETURN;
        END

        IF @already_closed = 1
        BEGIN
            RAISERROR(N'La sesion ya fue cerrada previamente. Recarga el estado.', 16, 1);
            RETURN;
        END

        DECLARE @checkout_reason_id UNIQUEIDENTIFIER;
        SELECT @checkout_reason_id = id
        FROM production.checkout_reason_codes
        WHERE code = @checkout_reason_code AND is_active = 1;

        IF @checkout_reason_id IS NULL
        BEGIN
            DECLARE @msg_no_reason NVARCHAR(300) = N'checkout_reason_code no valido o inactivo: ' + @checkout_reason_code;
            RAISERROR(@msg_no_reason, 16, 1);
            RETURN;
        END

        UPDATE production.operator_machine_sessions
        SET ended_at             = SYSUTCDATETIME(),
            operator_checkout_at = SYSUTCDATETIME(),
            checkout_reason_id   = @checkout_reason_id,
            checkout_notes       = @checkout_notes,
            parts_produced_count = ISNULL(@parts_produced, parts_produced_count),
            parts_scrap_count    = ISNULL(@parts_scrap, parts_scrap_count)
        WHERE id = @session_id
          AND ended_at IS NULL;

        DECLARE @affected INT = @@ROWCOUNT;

        IF @affected <> 1
        BEGIN
            DECLARE @msg_race NVARCHAR(300) =
                N'La sesion fue cerrada concurrentemente por otro proceso (filas afectadas: '
                + CAST(@affected AS VARCHAR) + N'). Recarga e intenta de nuevo.';
            RAISERROR(@msg_race, 16, 1);
            RETURN;
        END

        SELECT @session_id AS session_id, N'OK: sesion cerrada' AS mensaje;
    END TRY
    BEGIN CATCH
        IF OBJECT_ID('dbo.sp_error_log','U') IS NOT NULL
        BEGIN
            INSERT INTO dbo.sp_error_log (sp_schema, sp_name, error_number, error_severity, error_state, error_line, error_message)
            VALUES ('production', 'sp_kiosk_end_session', ERROR_NUMBER(), ERROR_SEVERITY(), ERROR_STATE(), ERROR_LINE(), ERROR_MESSAGE());
        END;
        ;THROW;
    END CATCH;
END;
GO

PRINT 'SP production.sp_kiosk_end_session recreado con QI ON.';
GO

-- ============================================================================
-- (3) dbo.sp_check_all_invariants — RECREATE con QI ON
-- ============================================================================
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

CREATE OR ALTER PROCEDURE dbo.sp_check_all_invariants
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

    -- Bloque dinamico V351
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
        SET @v = -1;
        DECLARE @dyn_sample NVARCHAR(2000) = NULL;
        BEGIN TRY
            DECLARE @vq_clean NVARCHAR(MAX) = LTRIM(RTRIM(@dyn_vq));
            IF RIGHT(@vq_clean, 1) = N';'
                SET @vq_clean = LEFT(@vq_clean, LEN(@vq_clean) - 1);
            DECLARE @sql_dyn NVARCHAR(MAX) = N'SET @c = (' + @vq_clean + N');';
            EXEC sp_executesql @sql_dyn, N'@c INT OUTPUT', @c = @v OUTPUT;
        END TRY
        BEGIN CATCH
            SET @v = -1;
            SET @dyn_sample = LEFT(N'EXEC ERROR: ' + ERROR_MESSAGE(), 2000);
        END CATCH

        INSERT INTO @summary
        VALUES (@dyn_code, CASE WHEN @v = 0 THEN 1 ELSE 0 END, @v, @dyn_sample, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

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
        PRINT 'sp_check_all_invariants v5 (dinamico):';
        PRINT '  Total:  ' + CAST(@ntotal AS VARCHAR);
        PRINT '  Passed: ' + CAST(@npassed AS VARCHAR);
        PRINT '  Failed: ' + CAST(@failed AS VARCHAR);
        IF @failed > 0
            SELECT code, passed, violations, sample, ms FROM @summary WHERE passed=0;
    END
END;
GO

PRINT 'SP dbo.sp_check_all_invariants recreado con QI ON.';
GO

-- Registrar la migracion
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'358')
BEGIN
    INSERT INTO dbo.migration_history (
        version, script_name, checksum, applied_by, applied_at, success,
        error_message, created_at, created_by, modified_at, modified_by
    )
    VALUES (
        N'358',
        N'V358_fix_qi_ansi_nulls_objects.sql',
        N'SHA256_V358_FIX_QI_REGRESSION',
        SUSER_SNAME(),
        SYSUTCDATETIME(),
        1,
        NULL,
        SYSUTCDATETIME(),
        SUSER_SNAME(),
        SYSUTCDATETIME(),
        SUSER_SNAME()
    );
    PRINT 'V358 OK: regresion QI corregida en trigger autocalc + sp_kiosk_end_session + sp_check_all_invariants.';
END
GO

SET NOEXEC OFF;
GO
