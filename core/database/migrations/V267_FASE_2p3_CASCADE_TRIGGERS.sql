-- ═════════════════════════════════════════════════════════════════════════════════
-- V267: FASE 2.3 — CASCADE UPDATE TRIGGERS
-- Fecha: 2026-05-10
-- Propósito: Crear 6 triggers que automatizan workflows críticos:
--            Gap 13: Supplier KPI updates + Inventory reorder automation
--            Gap 14: Quality incident escalation + SPC violation alerts
--            Gap 11: Downtime-triggered OEE review
--            Gap 12: Equipment failure → MTBF recalculation
-- Método: SSMS PURO - AFTER INSERT/UPDATE triggers con transacciones atómicas + TRY-CATCH
-- ═════════════════════════════════════════════════════════════════════════════════

USE [PaverBD];
GO

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

PRINT '';
PRINT '╔═════════════════════════════════════════════════════════════════════════════════╗';
PRINT '║      V267: CASCADE UPDATE TRIGGERS (FASE 2.3)                                   ║';
PRINT '║      6 triggers automating critical workflows (Gap 11-14)                       ║';
PRINT '╚═════════════════════════════════════════════════════════════════════════════════╝';
PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- SECCIÓN 1: GAP 13 TRIGGERS (Supply Chain)
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'SECCIÓN 1: GAP 13 TRIGGERS (Supply Chain - Supplier KPI & Inventory)';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

-- V267.1: TR_supplier_kpi_update
-- AFTER INSERT on gap13.supplier_kpi_history → Auto-update supplier scorecard
DROP TRIGGER IF EXISTS [gap13].[TR_supplier_kpi_update];
GO

CREATE TRIGGER [gap13].[TR_supplier_kpi_update]
ON [gap13].[supplier_kpi_history]
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    BEGIN TRY
        DECLARE @supplier_id UNIQUEIDENTIFIER;
        DECLARE @avg_quality_score DECIMAL(5,2);
        DECLARE @on_time_rate DECIMAL(5,2);
        DECLARE @days_lookback INT = 180;

        DECLARE supplier_cursor CURSOR FOR
        SELECT DISTINCT supplier_id FROM inserted;

        OPEN supplier_cursor;
        FETCH NEXT FROM supplier_cursor INTO @supplier_id;

        WHILE @@FETCH_STATUS = 0
        BEGIN
            -- Calculate quality score (last 6 months average)
            SELECT @avg_quality_score = AVG(CAST(quality_score AS DECIMAL(5,2)))
            FROM gap13.supplier_kpi_history
            WHERE supplier_id = @supplier_id
              AND kpi_date >= DATEADD(DAY, -@days_lookback, GETUTCDATE());

            -- Calculate on-time delivery rate (last 30 days)
            SELECT @on_time_rate = ROUND(100.0 * COUNT(CASE WHEN is_on_time = 1 THEN 1 END) /
                    NULLIF(COUNT(*), 0), 2)
            FROM gap13.supplier_kpi_history
            WHERE supplier_id = @supplier_id
              AND kpi_date >= DATEADD(DAY, -30, GETUTCDATE());

            -- Update supplier master record
            UPDATE gap13.suppliers
            SET
                quality_score = COALESCE(@avg_quality_score, quality_score),
                on_time_rate = COALESCE(@on_time_rate, on_time_rate),
                last_kpi_updated = GETUTCDATE()
            WHERE id = @supplier_id;

            FETCH NEXT FROM supplier_cursor INTO @supplier_id;
        END

        CLOSE supplier_cursor;
        DEALLOCATE supplier_cursor;

        PRINT '✅ Trigger TR_supplier_kpi_update executed successfully';

    END TRY
    BEGIN CATCH
        PRINT CONCAT('❌ ERROR in TR_supplier_kpi_update: ', ERROR_MESSAGE());
        THROW;
    END CATCH
END;
GO

PRINT '✅ Trigger TR_supplier_kpi_update created';

-- V267.2: TR_inventory_reorder_trigger
-- AFTER UPDATE on gap13.inventory_items quantity_on_hand
-- → Auto-generate purchase order if qty <= reorder_point
DROP TRIGGER IF EXISTS [gap13].[TR_inventory_reorder_trigger];
GO

CREATE TRIGGER [gap13].[TR_inventory_reorder_trigger]
ON [gap13].[inventory_items]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    BEGIN TRY
        -- Detect quantity_on_hand changes
        IF UPDATE(quantity_on_hand)
        BEGIN
            DECLARE @item_id UNIQUEIDENTIFIER;
            DECLARE @company_id UNIQUEIDENTIFIER;
            DECLARE @current_qty INT;
            DECLARE @reorder_point INT;
            DECLARE @reorder_qty INT;
            DECLARE @supplier_id UNIQUEIDENTIFIER;
            DECLARE @po_id UNIQUEIDENTIFIER;

            DECLARE reorder_cursor CURSOR FOR
            SELECT
                i.id,
                i.company_id,
                i.quantity_on_hand,
                i.reorder_point,
                i.reorder_quantity,
                i.preferred_supplier_id
            FROM inserted i
            WHERE i.quantity_on_hand <= i.reorder_point
              AND i.reorder_point > 0;

            OPEN reorder_cursor;
            FETCH NEXT FROM reorder_cursor INTO @item_id, @company_id, @current_qty,
                                                @reorder_point, @reorder_qty, @supplier_id;

            WHILE @@FETCH_STATUS = 0
            BEGIN
                -- Check if recent PO already exists (avoid duplicate orders)
                IF NOT EXISTS (
                    SELECT 1 FROM gap13.purchase_orders
                    WHERE item_id = @item_id
                      AND po_status IN ('DRAFT', 'PENDING', 'APPROVED')
                      AND created_at >= DATEADD(DAY, -7, GETUTCDATE())
                )
                BEGIN
                    -- Auto-generate purchase order
                    SET @po_id = NEWID();

                    INSERT INTO gap13.purchase_orders
                        (id, item_id, supplier_id, company_id, po_number, quantity_ordered,
                         unit_price, total_amount, po_status, created_at, created_by)
                    VALUES
                        (@po_id,
                         @item_id,
                         @supplier_id,
                         @company_id,
                         CONCAT('PO-', FORMAT(GETUTCDATE(), 'yyyyMMdd'), '-', CAST(ABS(CHECKSUM(NEWID())) % 10000 AS VARCHAR)),
                         @reorder_qty,
                         0.00,  -- Unit price will be fetched from supplier master
                         0.00,  -- Will be calculated
                         'DRAFT',
                         GETUTCDATE(),
                         SYSTEM_USER);

                    PRINT CONCAT('✅ Auto-generated PO ', @po_id, ' for item ', @item_id);
                END

                FETCH NEXT FROM reorder_cursor INTO @item_id, @company_id, @current_qty,
                                                    @reorder_point, @reorder_qty, @supplier_id;
            END

            CLOSE reorder_cursor;
            DEALLOCATE reorder_cursor;
        END

    END TRY
    BEGIN CATCH
        PRINT CONCAT('❌ ERROR in TR_inventory_reorder_trigger: ', ERROR_MESSAGE());
        THROW;
    END CATCH
END;
GO

PRINT '✅ Trigger TR_inventory_reorder_trigger created';

-- ═════════════════════════════════════════════════════════════════════════════════
-- SECCIÓN 2: GAP 14 TRIGGERS (Quality)
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'SECCIÓN 2: GAP 14 TRIGGERS (Quality - Incident Escalation & SPC Alerts)';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

-- V267.3: TR_quality_incident_escalation
-- AFTER INSERT on gap14.quality_incidents
-- → Auto-escalate if defect_count >= 5
DROP TRIGGER IF EXISTS [gap14].[TR_quality_incident_escalation];
GO

CREATE TRIGGER [gap14].[TR_quality_incident_escalation]
ON [gap14].[quality_incidents]
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    BEGIN TRY
        DECLARE @incident_id UNIQUEIDENTIFIER;
        DECLARE @defect_count INT;
        DECLARE @company_id UNIQUEIDENTIFIER;
        DECLARE @escalation_incident_id UNIQUEIDENTIFIER;

        DECLARE escalation_cursor CURSOR FOR
        SELECT id, defect_count, company_id
        FROM inserted
        WHERE defect_count >= 5;

        OPEN escalation_cursor;
        FETCH NEXT FROM escalation_cursor INTO @incident_id, @defect_count, @company_id;

        WHILE @@FETCH_STATUS = 0
        BEGIN
            -- Create escalation record
            SET @escalation_incident_id = NEWID();

            INSERT INTO gap14.quality_incidents
                (id, incident_number, incident_type, defect_description, defect_count,
                 incident_date, priority, company_id, created_at)
            VALUES
                (@escalation_incident_id,
                 CONCAT('ESC-', CAST(@incident_id AS VARCHAR(36))),
                 'ESCALATION',
                 CONCAT('Escalation from incident ', @incident_id, ' due to high defect count (', @defect_count, ')'),
                 @defect_count,
                 GETUTCDATE(),
                 'HIGH',
                 @company_id,
                 GETUTCDATE());

            PRINT CONCAT('⚠️  Escalation created for incident ', @incident_id, ' (defects: ', @defect_count, ')');

            FETCH NEXT FROM escalation_cursor INTO @incident_id, @defect_count, @company_id;
        END

        CLOSE escalation_cursor;
        DEALLOCATE escalation_cursor;

    END TRY
    BEGIN CATCH
        PRINT CONCAT('❌ ERROR in TR_quality_incident_escalation: ', ERROR_MESSAGE());
        THROW;
    END CATCH
END;
GO

PRINT '✅ Trigger TR_quality_incident_escalation created';

-- V267.4: TR_spc_violation_alert
-- AFTER INSERT on gap14.spc_measurements
-- → Call SPC analysis + create alert if Western Electric rule violated
DROP TRIGGER IF EXISTS [gap14].[TR_spc_violation_alert];
GO

CREATE TRIGGER [gap14].[TR_spc_violation_alert]
ON [gap14].[spc_measurements]
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    BEGIN TRY
        DECLARE @measurement_id UNIQUEIDENTIFIER;
        DECLARE @die_id UNIQUEIDENTIFIER;
        DECLARE @control_plan_char_id UNIQUEIDENTIFIER;
        DECLARE @company_id UNIQUEIDENTIFIER;
        DECLARE @violation_rule INT;

        DECLARE spc_cursor CURSOR FOR
        SELECT id, die_id, control_plan_char_id, company_id
        FROM inserted;

        OPEN spc_cursor;
        FETCH NEXT FROM spc_cursor INTO @measurement_id, @die_id, @control_plan_char_id, @company_id;

        WHILE @@FETCH_STATUS = 0
        BEGIN
            -- Execute SPC analysis (from V265)
            BEGIN TRY
                EXEC quality.sp_perform_spc_analysis_western_electric
                    @die_id = @die_id,
                    @control_plan_char_id = @control_plan_char_id,
                    @lookback_periods = 30,
                    @raise_error_on_failure = 0;

                -- Check if violation detected
                SELECT @violation_rule = spc_violation_rule_number
                FROM quality.spc_measurements
                WHERE id = @measurement_id
                  AND spc_out_of_control = 1;

                IF @violation_rule IS NOT NULL
                BEGIN
                    -- Create quality incident alert
                    INSERT INTO gap14.quality_incidents
                        (id, incident_number, incident_type, defect_description, defect_count,
                         incident_date, priority, company_id, created_at)
                    VALUES
                        (NEWID(),
                         CONCAT('SPC-ALERT-', CAST(@measurement_id AS VARCHAR(36))),
                         'SPC_VIOLATION',
                         CONCAT('Western Electric Rule ', @violation_rule, ' violation detected for die ', @die_id),
                         1,
                         GETUTCDATE(),
                         'HIGH',
                         @company_id,
                         GETUTCDATE());

                    PRINT CONCAT('🚨 SPC ALERT: Rule ', @violation_rule, ' violated for die ', @die_id);
                END
            END TRY
            BEGIN CATCH
                PRINT CONCAT('⚠️  SPC analysis error: ', ERROR_MESSAGE());
                -- Continue processing other measurements
            END CATCH

            FETCH NEXT FROM spc_cursor INTO @measurement_id, @die_id, @control_plan_char_id, @company_id;
        END

        CLOSE spc_cursor;
        DEALLOCATE spc_cursor;

    END TRY
    BEGIN CATCH
        PRINT CONCAT('❌ ERROR in TR_spc_violation_alert: ', ERROR_MESSAGE());
        THROW;
    END CATCH
END;
GO

PRINT '✅ Trigger TR_spc_violation_alert created';

-- ═════════════════════════════════════════════════════════════════════════════════
-- SECCIÓN 3: GAP 11 TRIGGER (OEE)
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'SECCIÓN 3: GAP 11 TRIGGER (OEE - Downtime-triggered Review)';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

-- V267.5: TR_downtime_triggers_oee_review
-- AFTER INSERT on oee.downtime_events
-- → Mark OEE metrics for review on same machine/date
DROP TRIGGER IF EXISTS [oee].[TR_downtime_triggers_oee_review];
GO

CREATE TRIGGER [oee].[TR_downtime_triggers_oee_review]
ON [oee].[downtime_events]
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    BEGIN TRY
        UPDATE om
        SET
            om.needs_review = 1,
            om.review_reason = CONCAT('Downtime event on ', CAST(GETUTCDATE() AS DATE)),
            om.review_requested_date = GETUTCDATE()
        FROM oee.oee_metrics om
        INNER JOIN inserted i ON om.machine_id = i.machine_id
        WHERE CAST(om.measurement_date AS DATE) = CAST(i.downtime_start AS DATE)
          AND om.needs_review = 0;

        PRINT CONCAT('✅ Marked ', @@ROWCOUNT, ' OEE metrics for review due to downtime events');

    END TRY
    BEGIN CATCH
        PRINT CONCAT('❌ ERROR in TR_downtime_triggers_oee_review: ', ERROR_MESSAGE());
        THROW;
    END CATCH
END;
GO

PRINT '✅ Trigger TR_downtime_triggers_oee_review created';

-- ═════════════════════════════════════════════════════════════════════════════════
-- SECCIÓN 4: GAP 12 TRIGGER (Maintenance)
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'SECCIÓN 4: GAP 12 TRIGGER (Maintenance - Equipment Failure → MTBF Update)';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

-- V267.6: TR_equipment_failure_mtbf_update
-- AFTER INSERT on maintenance.equipment_failures
-- → Update MTBF record + recalculate Weibull parameters
DROP TRIGGER IF EXISTS [maintenance].[TR_equipment_failure_mtbf_update];
GO

CREATE TRIGGER [maintenance].[TR_equipment_failure_mtbf_update]
ON [maintenance].[equipment_failures]
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    BEGIN TRY
        DECLARE @equipment_id UNIQUEIDENTIFIER;
        DECLARE @failure_date DATETIME2;

        DECLARE failure_cursor CURSOR FOR
        SELECT equipment_id, failure_date FROM inserted;

        OPEN failure_cursor;
        FETCH NEXT FROM failure_cursor INTO @equipment_id, @failure_date;

        WHILE @@FETCH_STATUS = 0
        BEGIN
            -- Update equipment_mtbf last_failure_date
            UPDATE maintenance.equipment_mtbf
            SET
                last_failure_date = @failure_date,
                failure_count = failure_count + 1,
                last_updated = GETUTCDATE()
            WHERE id = @equipment_id;

            -- Recalculate Weibull parameters (call SP from V265)
            BEGIN TRY
                EXEC maintenance.sp_calculate_weibull_mtbf
                    @equipment_id = @equipment_id,
                    @confidence_level = 0.95,
                    @min_samples = 5,
                    @raise_error_on_failure = 0;

                PRINT CONCAT('✅ Weibull recalculated for equipment ', @equipment_id);
            END TRY
            BEGIN CATCH
                PRINT CONCAT('⚠️  Weibull calculation skipped: ', ERROR_MESSAGE());
                -- Continue - don't block on calculation failure
            END CATCH

            FETCH NEXT FROM failure_cursor INTO @equipment_id, @failure_date;
        END

        CLOSE failure_cursor;
        DEALLOCATE failure_cursor;

    END TRY
    BEGIN CATCH
        PRINT CONCAT('❌ ERROR in TR_equipment_failure_mtbf_update: ', ERROR_MESSAGE());
        THROW;
    END CATCH
END;
GO

PRINT '✅ Trigger TR_equipment_failure_mtbf_update created';

-- ═════════════════════════════════════════════════════════════════════════════════
-- SECCIÓN 5: VERIFICACIÓN DE TRIGGERS
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'SECCIÓN 5: TRIGGER VERIFICATION';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

SELECT
    SCHEMA_NAME(s.schema_id) AS schema_name,
    t.name AS trigger_name,
    o.name AS table_name,
    OBJECTPROPERTY(t.object_id, 'ExecIsInsteadOfTrigger') AS is_instead_of,
    OBJECTPROPERTY(t.object_id, 'ExecIsAfterInsertTrigger') AS is_after_insert,
    OBJECTPROPERTY(t.object_id, 'ExecIsAfterUpdateTrigger') AS is_after_update,
    OBJECTPROPERTY(t.object_id, 'ExecIsDisabledTrigger') AS is_disabled
FROM sys.triggers t
INNER JOIN sys.objects o ON t.parent_object_id = o.object_id
INNER JOIN sys.schemas s ON o.schema_id = s.schema_id
WHERE t.name IN (
    'TR_supplier_kpi_update',
    'TR_inventory_reorder_trigger',
    'TR_quality_incident_escalation',
    'TR_spc_violation_alert',
    'TR_downtime_triggers_oee_review',
    'TR_equipment_failure_mtbf_update'
)
ORDER BY schema_name, trigger_name;

PRINT '';
PRINT '╔═════════════════════════════════════════════════════════════════════════════════╗';
PRINT '║      V267 MIGRATION COMPLETE - 6 cascade triggers deployed                      ║';
PRINT '║      Automatic workflows active for Gaps 11-14 supply chain & quality           ║';
PRINT '╚═════════════════════════════════════════════════════════════════════════════════╝';
PRINT '';

GO
