-- ============================================================================
-- V412 — Fix masivo triggers tr_*_audit sin guard @@ROWCOUNT=0
-- ============================================================================
-- ADR-019 BD perfecta v2 / sesión 2026-05-23.
-- Generado automáticamente por scripts/generate_v412_trigger_patch.py.
-- Cada ALTER TRIGGER añade 'IF @@ROWCOUNT = 0 RETURN' tras AS BEGIN y
-- 'IF @op IS NULL RETURN' tras DECLARE @op (guard defensivo).
-- ============================================================================

-- [1] dome_sentry.tr_verification_log_audit ON dome_sentry.verification_log
GO
ALTER TRIGGER [dome_sentry].[tr_verification_log_audit] ON [dome_sentry].[verification_log]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('verification_log', 'dome_sentry', @operation, CURRENT_USER)
    END
GO

-- [2] dome_time.tr_clock_anomalies_audit ON dome_time.clock_anomalies
GO
-- [355] dome_time.tr_clock_anomalies_audit (TRIGGER)
ALTER TRIGGER [dome_time].[tr_clock_anomalies_audit] ON [dome_time].[clock_anomalies]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('clock_anomalies', 'dome_time', @operation, CURRENT_USER)
    END
GO

-- [3] dome_time.tr_heartbeat_audit ON dome_time.heartbeat
GO
-- [356] dome_time.tr_heartbeat_audit (TRIGGER)
ALTER TRIGGER [dome_time].[tr_heartbeat_audit] ON [dome_time].[heartbeat]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('heartbeat', 'dome_time', @operation, CURRENT_USER)
    END
GO

-- [4] engineering.tr_adjustment_diaries_audit ON engineering.adjustment_diaries
GO
-- [359] engineering.tr_adjustment_diaries_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_adjustment_diaries_audit] ON [engineering].[adjustment_diaries]
            AFTER INSERT, UPDATE, DELETE
            AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

                INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
                SELECT 'adjustment_diaries', 0, 'INSERT', SYSTEM_USER, 'engineering'
                WHERE EXISTS (SELECT 1 FROM inserted)
            END
GO

-- [5] engineering.tr_cam_executions_audit ON engineering.cam_executions
GO
-- [360] engineering.tr_cam_executions_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_cam_executions_audit] ON [engineering].[cam_executions]
            AFTER INSERT, UPDATE, DELETE
            AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

                INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
                SELECT 'cam_executions', 0, 'INSERT', SYSTEM_USER, 'engineering'
                WHERE EXISTS (SELECT 1 FROM inserted)
            END
GO

-- [6] engineering.tr_cam_templates_audit ON engineering.cam_templates
GO
-- [361] engineering.tr_cam_templates_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_cam_templates_audit] ON [engineering].[cam_templates]
            AFTER INSERT, UPDATE, DELETE
            AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

                INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
                SELECT 'cam_templates', 0, 'INSERT', SYSTEM_USER, 'engineering'
                WHERE EXISTS (SELECT 1 FROM inserted)
            END
GO

-- [7] engineering.tr_change_orders_audit ON engineering.change_orders
GO
-- [362] engineering.tr_change_orders_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_change_orders_audit] ON [engineering].[change_orders]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'change_orders', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [8] engineering.tr_component_3d_models_audit ON engineering.component_3d_models
GO
-- [363] engineering.tr_component_3d_models_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_component_3d_models_audit] ON [engineering].[component_3d_models]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'component_3d_models', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [9] engineering.tr_component_instances_audit ON engineering.component_instances
GO
-- [364] engineering.tr_component_instances_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_component_instances_audit] ON [engineering].[component_instances]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'component_instances', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [10] engineering.tr_component_interchangeable_audit ON engineering.component_interchangeable
GO
-- [365] engineering.tr_component_interchangeable_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_component_interchangeable_audit] ON [engineering].[component_interchangeable]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'component_interchangeable', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [11] engineering.tr_component_phase_templates_audit ON engineering.component_phase_templates
GO
-- [366] engineering.tr_component_phase_templates_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_component_phase_templates_audit] ON [engineering].[component_phase_templates]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'component_phase_templates', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [12] engineering.tr_customers_audit ON engineering.customers
GO
-- [367] engineering.tr_customers_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_customers_audit] ON [engineering].[customers]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'customers', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [13] engineering.tr_design_projects_audit ON engineering.design_projects
GO
-- [368] engineering.tr_design_projects_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_design_projects_audit] ON [engineering].[design_projects]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'design_projects', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [14] engineering.tr_design_review_items_audit ON engineering.design_review_items
GO
-- [369] engineering.tr_design_review_items_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_design_review_items_audit] ON [engineering].[design_review_items]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'design_review_items', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [15] engineering.tr_design_reviews_audit ON engineering.design_reviews
GO
-- [370] engineering.tr_design_reviews_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_design_reviews_audit] ON [engineering].[design_reviews]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'design_reviews', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [16] engineering.tr_design_tasks_audit ON engineering.design_tasks
GO
-- [371] engineering.tr_design_tasks_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_design_tasks_audit] ON [engineering].[design_tasks]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'design_tasks', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [17] engineering.tr_design_time_entries_audit ON engineering.design_time_entries
GO
-- [372] engineering.tr_design_time_entries_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_design_time_entries_audit] ON [engineering].[design_time_entries]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'design_time_entries', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [18] engineering.tr_detected_features_audit ON engineering.detected_features
GO
-- [373] engineering.tr_detected_features_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_detected_features_audit] ON [engineering].[detected_features]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'detected_features', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [19] engineering.tr_die_bom_audit ON engineering.die_bom
GO
-- [374] engineering.tr_die_bom_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_die_bom_audit] ON [engineering].[die_bom]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'die_bom', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [20] engineering.tr_die_budgets_audit ON engineering.die_budgets
GO
-- [375] engineering.tr_die_budgets_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_die_budgets_audit] ON [engineering].[die_budgets]
            AFTER INSERT, UPDATE, DELETE
            AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

                INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
                SELECT 'die_budgets', 0, 'INSERT', SYSTEM_USER, 'engineering'
                WHERE EXISTS (SELECT 1 FROM inserted)
            END
GO

-- [21] engineering.tr_die_drawings_audit ON engineering.die_drawings
GO
-- [377] engineering.tr_die_drawings_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_die_drawings_audit] ON [engineering].[die_drawings]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'die_drawings', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [22] engineering.tr_die_improvement_actions_audit ON engineering.die_improvement_actions
GO
-- [378] engineering.tr_die_improvement_actions_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_die_improvement_actions_audit] ON [engineering].[die_improvement_actions]
            AFTER INSERT, UPDATE, DELETE
            AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

                INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
                SELECT 'die_improvement_actions', 0, 'INSERT', SYSTEM_USER, 'engineering'
                WHERE EXISTS (SELECT 1 FROM inserted)
            END
GO

-- [23] engineering.tr_die_modification_tasks_audit ON engineering.die_modification_tasks
GO
-- [379] engineering.tr_die_modification_tasks_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_die_modification_tasks_audit] ON [engineering].[die_modification_tasks]
            AFTER INSERT, UPDATE, DELETE
            AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

                INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
                SELECT 'die_modification_tasks', 0, 'INSERT', SYSTEM_USER, 'engineering'
                WHERE EXISTS (SELECT 1 FROM inserted)
            END
GO

-- [24] engineering.tr_die_modifications_audit ON engineering.die_modifications
GO
-- [380] engineering.tr_die_modifications_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_die_modifications_audit] ON [engineering].[die_modifications]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'die_modifications', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [25] engineering.tr_die_production_map_audit ON engineering.die_production_map
GO
-- [381] engineering.tr_die_production_map_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_die_production_map_audit] ON [engineering].[die_production_map]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'die_production_map', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [26] engineering.tr_die_revisions_audit ON engineering.die_revisions
GO
-- [382] engineering.tr_die_revisions_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_die_revisions_audit] ON [engineering].[die_revisions]
            AFTER INSERT, UPDATE, DELETE
            AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

                INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
                SELECT 'die_revisions', 0, 'INSERT', SYSTEM_USER, 'engineering'
                WHERE EXISTS (SELECT 1 FROM inserted)
            END
GO

-- [27] engineering.tr_die_station_operations_audit ON engineering.die_station_operations
GO
-- [383] engineering.tr_die_station_operations_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_die_station_operations_audit] ON [engineering].[die_station_operations]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'die_station_operations', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [28] engineering.tr_die_wear_counters_audit ON engineering.die_wear_counters
GO
-- [384] engineering.tr_die_wear_counters_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_die_wear_counters_audit] ON [engineering].[die_wear_counters]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'die_wear_counters', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [29] engineering.tr_dies_versions_audit ON engineering.dies_versions
GO
-- [385] engineering.tr_dies_versions_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_dies_versions_audit] ON [engineering].[dies_versions]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'dies_versions', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [30] engineering.tr_engineering_reviews_audit ON engineering.engineering_reviews
GO
-- [386] engineering.tr_engineering_reviews_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_engineering_reviews_audit] ON [engineering].[engineering_reviews]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'engineering_reviews', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [31] engineering.tr_external_project_costs_audit ON engineering.external_project_costs
GO
-- [387] engineering.tr_external_project_costs_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_external_project_costs_audit] ON [engineering].[external_project_costs]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'external_project_costs', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [32] engineering.tr_external_project_documents_audit ON engineering.external_project_documents
GO
-- [388] engineering.tr_external_project_documents_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_external_project_documents_audit] ON [engineering].[external_project_documents]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'external_project_documents', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [33] engineering.tr_external_project_milestones_audit ON engineering.external_project_milestones
GO
-- [389] engineering.tr_external_project_milestones_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_external_project_milestones_audit] ON [engineering].[external_project_milestones]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'external_project_milestones', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [34] engineering.tr_external_projects_audit ON engineering.external_projects
GO
-- [390] engineering.tr_external_projects_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_external_projects_audit] ON [engineering].[external_projects]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'external_projects', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [35] engineering.tr_feasibility_studies_audit ON engineering.feasibility_studies
GO
-- [391] engineering.tr_feasibility_studies_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_feasibility_studies_audit] ON [engineering].[feasibility_studies]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'feasibility_studies', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [36] engineering.tr_feature_rules_audit ON engineering.feature_rules
GO
-- [392] engineering.tr_feature_rules_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_feature_rules_audit] ON [engineering].[feature_rules]
            AFTER INSERT, UPDATE, DELETE
            AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

                INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
                SELECT 'feature_rules', 0, 'INSERT', SYSTEM_USER, 'engineering'
                WHERE EXISTS (SELECT 1 FROM inserted)
            END
GO

-- [37] engineering.tr_geometry_analysis_audit ON engineering.geometry_analysis
GO
-- [393] engineering.tr_geometry_analysis_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_geometry_analysis_audit] ON [engineering].[geometry_analysis]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'geometry_analysis', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [38] engineering.tr_machining_phase_estimates_audit ON engineering.machining_phase_estimates
GO
-- [394] engineering.tr_machining_phase_estimates_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_machining_phase_estimates_audit] ON [engineering].[machining_phase_estimates]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'machining_phase_estimates', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [39] engineering.tr_machining_template_phases_audit ON engineering.machining_template_phases
GO
-- [395] engineering.tr_machining_template_phases_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_machining_template_phases_audit] ON [engineering].[machining_template_phases]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'machining_template_phases', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [40] engineering.tr_machining_templates_audit ON engineering.machining_templates
GO
-- [396] engineering.tr_machining_templates_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_machining_templates_audit] ON [engineering].[machining_templates]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'machining_templates', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [41] engineering.tr_manufacturing_template_phases_audit ON engineering.manufacturing_template_phases
GO
-- [397] engineering.tr_manufacturing_template_phases_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_manufacturing_template_phases_audit] ON [engineering].[manufacturing_template_phases]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'manufacturing_template_phases', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [42] engineering.tr_manufacturing_templates_audit ON engineering.manufacturing_templates
GO
-- [398] engineering.tr_manufacturing_templates_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_manufacturing_templates_audit] ON [engineering].[manufacturing_templates]
            AFTER INSERT, UPDATE, DELETE
            AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

                INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
                SELECT 'manufacturing_templates', 0, 'INSERT', SYSTEM_USER, 'engineering'
                WHERE EXISTS (SELECT 1 FROM inserted)
            END
GO

-- [43] engineering.tr_material_certificates_audit ON engineering.material_certificates
GO
-- [399] engineering.tr_material_certificates_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_material_certificates_audit] ON [engineering].[material_certificates]
            AFTER INSERT, UPDATE, DELETE
            AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

                INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
                SELECT 'material_certificates', 0, 'INSERT', SYSTEM_USER, 'engineering'
                WHERE EXISTS (SELECT 1 FROM inserted)
            END
GO

-- [44] engineering.tr_material_norms_audit ON engineering.material_norms
GO
-- [400] engineering.tr_material_norms_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_material_norms_audit] ON [engineering].[material_norms]
            AFTER INSERT, UPDATE, DELETE
            AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

                INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
                SELECT 'material_norms', 0, 'INSERT', SYSTEM_USER, 'engineering'
                WHERE EXISTS (SELECT 1 FROM inserted)
            END
GO

-- [45] engineering.tr_normalized_component_attachments_audit ON engineering.normalized_component_attachments
GO
-- [401] engineering.tr_normalized_component_attachments_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_normalized_component_attachments_audit] ON [engineering].[normalized_component_attachments]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'normalized_component_attachments', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [46] engineering.tr_normalized_components_audit ON engineering.normalized_components
GO
-- [402] engineering.tr_normalized_components_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_normalized_components_audit] ON [engineering].[normalized_components]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'normalized_components', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [47] engineering.tr_packaging_specs_audit ON engineering.packaging_specs
GO
-- [403] engineering.tr_packaging_specs_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_packaging_specs_audit] ON [engineering].[packaging_specs]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'packaging_specs', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [48] engineering.tr_press_lines_audit ON engineering.press_lines
GO
-- [405] engineering.tr_press_lines_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_press_lines_audit] ON [engineering].[press_lines]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'press_lines', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [49] engineering.tr_press_setup_recipes_audit ON engineering.press_setup_recipes
GO
-- [406] engineering.tr_press_setup_recipes_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_press_setup_recipes_audit] ON [engineering].[press_setup_recipes]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'press_setup_recipes', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [50] engineering.tr_process_parameters_audit ON engineering.process_parameters
GO
-- [407] engineering.tr_process_parameters_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_process_parameters_audit] ON [engineering].[process_parameters]
            AFTER INSERT, UPDATE, DELETE
            AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

                INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
                SELECT 'process_parameters', 0, 'INSERT', SYSTEM_USER, 'engineering'
                WHERE EXISTS (SELECT 1 FROM inserted)
            END
GO

-- [51] engineering.tr_process_types_audit ON engineering.process_types
GO
-- [408] engineering.tr_process_types_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_process_types_audit] ON [engineering].[process_types]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'process_types', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [52] engineering.tr_product_versions_audit ON engineering.product_versions
GO
-- [409] engineering.tr_product_versions_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_product_versions_audit] ON [engineering].[product_versions]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'product_versions', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [53] engineering.tr_products_audit ON engineering.products
GO
-- [410] engineering.tr_products_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_products_audit] ON [engineering].[products]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'products', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [54] engineering.tr_raw_material_lots_audit ON engineering.raw_material_lots
GO
-- [411] engineering.tr_raw_material_lots_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_raw_material_lots_audit] ON [engineering].[raw_material_lots]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'raw_material_lots', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [55] engineering.tr_raw_materials_audit ON engineering.raw_materials
GO
-- [412] engineering.tr_raw_materials_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_raw_materials_audit] ON [engineering].[raw_materials]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'raw_materials', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [56] engineering.tr_rejected_dies_audit ON engineering.rejected_dies
GO
-- [413] engineering.tr_rejected_dies_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_rejected_dies_audit] ON [engineering].[rejected_dies]
            AFTER INSERT, UPDATE, DELETE
            AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

                INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
                SELECT 'rejected_dies', 0, 'INSERT', SYSTEM_USER, 'engineering'
                WHERE EXISTS (SELECT 1 FROM inserted)
            END
GO

-- [57] engineering.tr_simulation_results_audit ON engineering.simulation_results
GO
-- [414] engineering.tr_simulation_results_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_simulation_results_audit] ON [engineering].[simulation_results]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'simulation_results', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [58] engineering.tr_stamping_material_library_audit ON engineering.stamping_material_library
GO
-- [415] engineering.tr_stamping_material_library_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_stamping_material_library_audit] ON [engineering].[stamping_material_library]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'stamping_material_library', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [59] engineering.tr_strip_designs_audit ON engineering.strip_designs
GO
-- [416] engineering.tr_strip_designs_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_strip_designs_audit] ON [engineering].[strip_designs]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'strip_designs', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [60] engineering.tr_strip_studies_audit ON engineering.strip_studies
GO
-- [417] engineering.tr_strip_studies_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_strip_studies_audit] ON [engineering].[strip_studies]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'strip_studies', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [61] engineering.tr_strip_study_results_audit ON engineering.strip_study_results
GO
-- [418] engineering.tr_strip_study_results_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_strip_study_results_audit] ON [engineering].[strip_study_results]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'strip_study_results', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [62] engineering.tr_tolerance_feedback_audit ON engineering.tolerance_feedback
GO
-- [419] engineering.tr_tolerance_feedback_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_tolerance_feedback_audit] ON [engineering].[tolerance_feedback]
            AFTER INSERT, UPDATE, DELETE
            AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

                INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
                SELECT 'tolerance_feedback', 0, 'INSERT', SYSTEM_USER, 'engineering'
                WHERE EXISTS (SELECT 1 FROM inserted)
            END
GO

-- [63] engineering.tr_toollife_stats_audit ON engineering.toollife_stats
GO
-- [420] engineering.tr_toollife_stats_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_toollife_stats_audit] ON [engineering].[toollife_stats]
            AFTER INSERT, UPDATE, DELETE
            AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

                INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
                SELECT 'toollife_stats', 0, 'INSERT', SYSTEM_USER, 'engineering'
                WHERE EXISTS (SELECT 1 FROM inserted)
            END
GO

-- [64] engineering.tr_tryout_adjustments_audit ON engineering.tryout_adjustments
GO
-- [421] engineering.tr_tryout_adjustments_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_tryout_adjustments_audit] ON [engineering].[tryout_adjustments]
            AFTER INSERT, UPDATE, DELETE
            AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

                INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
                SELECT 'tryout_adjustments', 0, 'INSERT', SYSTEM_USER, 'engineering'
                WHERE EXISTS (SELECT 1 FROM inserted)
            END
GO

-- [65] engineering.tr_tryout_measurements_audit ON engineering.tryout_measurements
GO
-- [422] engineering.tr_tryout_measurements_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_tryout_measurements_audit] ON [engineering].[tryout_measurements]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'tryout_measurements', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [66] engineering.tr_tryout_sessions_audit ON engineering.tryout_sessions
GO
-- [423] engineering.tr_tryout_sessions_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_tryout_sessions_audit] ON [engineering].[tryout_sessions]
            AFTER INSERT, UPDATE, DELETE
            AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

                INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
                SELECT 'tryout_sessions', 0, 'INSERT', SYSTEM_USER, 'engineering'
                WHERE EXISTS (SELECT 1 FROM inserted)
            END
GO

-- [67] engineering.tr_visi_color_standards_audit ON engineering.visi_color_standards
GO
-- [424] engineering.tr_visi_color_standards_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_visi_color_standards_audit] ON [engineering].[visi_color_standards]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'visi_color_standards', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [68] engineering.tr_visi_sync_log_audit ON engineering.visi_sync_log
GO
-- [425] engineering.tr_visi_sync_log_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_visi_sync_log_audit] ON [engineering].[visi_sync_log]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'visi_sync_log', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [69] engineering.tr_wear_model_params_audit ON engineering.wear_model_params
GO
-- [426] engineering.tr_wear_model_params_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_wear_model_params_audit] ON [engineering].[wear_model_params]
            AFTER INSERT, UPDATE, DELETE
            AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

                INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
                SELECT 'wear_model_params', 0, 'INSERT', SYSTEM_USER, 'engineering'
                WHERE EXISTS (SELECT 1 FROM inserted)
            END
GO

-- [70] engineering.tr_wire_edm_calculations_audit ON engineering.wire_edm_calculations
GO
-- [427] engineering.tr_wire_edm_calculations_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_wire_edm_calculations_audit] ON [engineering].[wire_edm_calculations]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'wire_edm_calculations', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [71] engineering.tr_wire_edm_machine_speeds_audit ON engineering.wire_edm_machine_speeds
GO
-- [428] engineering.tr_wire_edm_machine_speeds_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_wire_edm_machine_speeds_audit] ON [engineering].[wire_edm_machine_speeds]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'wire_edm_machine_speeds', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [72] engineering.tr_wire_edm_speed_presets_audit ON engineering.wire_edm_speed_presets
GO
-- [429] engineering.tr_wire_edm_speed_presets_audit (TRIGGER)
ALTER TRIGGER [engineering].[tr_wire_edm_speed_presets_audit] ON [engineering].[wire_edm_speed_presets]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'wire_edm_speed_presets', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [73] financial.tr_invoice_lines_audit ON financial.invoice_lines
GO
ALTER TRIGGER [financial].[tr_invoice_lines_audit] ON [financial].[invoice_lines] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = 'UPDATE';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = 'INSERT';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = 'DELETE';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT 'invoice_lines', @op, SYSTEM_USER, 'financial';
END
GO

-- [74] financial.tr_payments_audit ON financial.payments
GO
ALTER TRIGGER [financial].[tr_payments_audit] ON [financial].[payments] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = 'UPDATE';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = 'INSERT';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = 'DELETE';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT 'payments', @op, SYSTEM_USER, 'financial';
END
GO

-- [75] financial.tr_project_profitability_audit ON financial.project_profitability
GO
ALTER TRIGGER [financial].[tr_project_profitability_audit] ON [financial].[project_profitability] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = 'UPDATE';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = 'INSERT';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = 'DELETE';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT 'project_profitability', @op, SYSTEM_USER, 'financial';
END
GO

-- [76] financial.tr_project_risk_scenarios_audit ON financial.project_risk_scenarios
GO
ALTER TRIGGER [financial].[tr_project_risk_scenarios_audit] ON [financial].[project_risk_scenarios] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = 'UPDATE';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = 'INSERT';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = 'DELETE';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT 'project_risk_scenarios', @op, SYSTEM_USER, 'financial';
END
GO

-- [77] fiscal.tr_modelo_303_audit ON fiscal.modelo_303
GO
-- [506] fiscal.tr_modelo_303_audit (TRIGGER)
ALTER TRIGGER [fiscal].[tr_modelo_303_audit] ON [fiscal].[modelo_303]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('modelo_303', 'fiscal', @operation, CURRENT_USER)
    END
GO

-- [78] integration.tr_ai_escalation_config_audit ON integration.ai_escalation_config
GO
-- [508] integration.tr_ai_escalation_config_audit (TRIGGER)
ALTER TRIGGER [integration].[tr_ai_escalation_config_audit] ON [integration].[ai_escalation_config]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('ai_escalation_config', 'integration', @operation, CURRENT_USER)
    END
GO

-- [79] integration.tr_ai_escalation_log_audit ON integration.ai_escalation_log
GO
-- [509] integration.tr_ai_escalation_log_audit (TRIGGER)
ALTER TRIGGER [integration].[tr_ai_escalation_log_audit] ON [integration].[ai_escalation_log]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('ai_escalation_log', 'integration', @operation, CURRENT_USER)
    END
GO

-- [80] integration.tr_ai_interactions_audit ON integration.ai_interactions
GO
-- [510] integration.tr_ai_interactions_audit (TRIGGER)
ALTER TRIGGER [integration].[tr_ai_interactions_audit] ON [integration].[ai_interactions]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('ai_interactions', 'integration', @operation, CURRENT_USER)
    END
GO

-- [81] integration.tr_api_exposure_config_audit ON integration.api_exposure_config
GO
-- [511] integration.tr_api_exposure_config_audit (TRIGGER)
ALTER TRIGGER [integration].[tr_api_exposure_config_audit] ON [integration].[api_exposure_config]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('api_exposure_config', 'integration', @operation, CURRENT_USER)
    END
GO

-- [82] integration.tr_chronos_capacity_audit ON integration.chronos_capacity
GO
-- [512] integration.tr_chronos_capacity_audit (TRIGGER)
ALTER TRIGGER [integration].[tr_chronos_capacity_audit] ON [integration].[chronos_capacity]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('chronos_capacity', 'integration', @operation, CURRENT_USER)
    END
GO

-- [83] integration.tr_chronos_schedule_audit ON integration.chronos_schedule
GO
-- [513] integration.tr_chronos_schedule_audit (TRIGGER)
ALTER TRIGGER [integration].[tr_chronos_schedule_audit] ON [integration].[chronos_schedule]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('chronos_schedule', 'integration', @operation, CURRENT_USER)
    END
GO

-- [84] integration.tr_connectors_audit ON integration.connectors
GO
-- [514] integration.tr_connectors_audit (TRIGGER)
ALTER TRIGGER [integration].[tr_connectors_audit] ON [integration].[connectors]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('connectors', 'integration', @operation, CURRENT_USER)
    END
GO

-- [85] integration.tr_email_index_audit ON integration.email_index
GO
-- [515] integration.tr_email_index_audit (TRIGGER)
ALTER TRIGGER [integration].[tr_email_index_audit] ON [integration].[email_index]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('email_index', 'integration', @operation, CURRENT_USER)
    END
GO

-- [86] integration.tr_m365_email_log_audit ON integration.m365_email_log
GO
-- [516] integration.tr_m365_email_log_audit (TRIGGER)
ALTER TRIGGER [integration].[tr_m365_email_log_audit] ON [integration].[m365_email_log]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('m365_email_log', 'integration', @operation, CURRENT_USER)
    END
GO

-- [87] integration.tr_m365_email_rules_audit ON integration.m365_email_rules
GO
-- [517] integration.tr_m365_email_rules_audit (TRIGGER)
ALTER TRIGGER [integration].[tr_m365_email_rules_audit] ON [integration].[m365_email_rules]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('m365_email_rules', 'integration', @operation, CURRENT_USER)
    END
GO

-- [88] integration.tr_sage_entity_map_audit ON integration.sage_entity_map
GO
-- [518] integration.tr_sage_entity_map_audit (TRIGGER)
ALTER TRIGGER [integration].[tr_sage_entity_map_audit] ON [integration].[sage_entity_map]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('sage_entity_map', 'integration', @operation, CURRENT_USER)
    END
GO

-- [89] integration.tr_sage_pending_exports_audit ON integration.sage_pending_exports
GO
-- [519] integration.tr_sage_pending_exports_audit (TRIGGER)
ALTER TRIGGER [integration].[tr_sage_pending_exports_audit] ON [integration].[sage_pending_exports]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('sage_pending_exports', 'integration', @operation, CURRENT_USER)
    END
GO

-- [90] integration.tr_sage_sync_config_audit ON integration.sage_sync_config
GO
-- [520] integration.tr_sage_sync_config_audit (TRIGGER)
ALTER TRIGGER [integration].[tr_sage_sync_config_audit] ON [integration].[sage_sync_config]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('sage_sync_config', 'integration', @operation, CURRENT_USER)
    END
GO

-- [91] integration.tr_sage_sync_log_audit ON integration.sage_sync_log
GO
-- [521] integration.tr_sage_sync_log_audit (TRIGGER)
ALTER TRIGGER [integration].[tr_sage_sync_log_audit] ON [integration].[sage_sync_log]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('sage_sync_log', 'integration', @operation, CURRENT_USER)
    END
GO

-- [92] integration.tr_warehouse_movements_audit ON integration.warehouse_movements
GO
-- [522] integration.tr_warehouse_movements_audit (TRIGGER)
ALTER TRIGGER [integration].[tr_warehouse_movements_audit] ON [integration].[warehouse_movements]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('warehouse_movements', 'integration', @operation, CURRENT_USER)
    END
GO

-- [93] integration.tr_warehouse_zones_audit ON integration.warehouse_zones
GO
-- [523] integration.tr_warehouse_zones_audit (TRIGGER)
ALTER TRIGGER [integration].[tr_warehouse_zones_audit] ON [integration].[warehouse_zones]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('warehouse_zones', 'integration', @operation, CURRENT_USER)
    END
GO

-- [94] isa95.tr_equipment_hierarchy_audit ON isa95.equipment_hierarchy
GO
-- [540] isa95.tr_equipment_hierarchy_audit (TRIGGER)
ALTER TRIGGER [isa95].[tr_equipment_hierarchy_audit] ON [isa95].[equipment_hierarchy]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('equipment_hierarchy', 'isa95', @operation, CURRENT_USER)
    END
GO

-- [95] it.tr_tickets_audit ON it.tickets
GO
-- [542] it.tr_tickets_audit (TRIGGER)
ALTER TRIGGER [it].[tr_tickets_audit] ON [it].[tickets]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('tickets', 'it', @operation, CURRENT_USER)
    END
GO

-- [96] knowledge.tr_acta_decisions_audit ON knowledge.acta_decisions
GO
-- [544] knowledge.tr_acta_decisions_audit (TRIGGER)
ALTER TRIGGER [knowledge].[tr_acta_decisions_audit] ON [knowledge].[acta_decisions]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('acta_decisions', 'knowledge', @operation, CURRENT_USER)
    END
GO

-- [97] knowledge.tr_entries_audit ON knowledge.entries
GO
-- [545] knowledge.tr_entries_audit (TRIGGER)
ALTER TRIGGER [knowledge].[tr_entries_audit] ON [knowledge].[entries]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('entries', 'knowledge', @operation, CURRENT_USER)
    END
GO

-- [98] knowledge.tr_entry_attachments_audit ON knowledge.entry_attachments
GO
-- [546] knowledge.tr_entry_attachments_audit (TRIGGER)
ALTER TRIGGER [knowledge].[tr_entry_attachments_audit] ON [knowledge].[entry_attachments]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('entry_attachments', 'knowledge', @operation, CURRENT_USER)
    END
GO

-- [99] knowledge.tr_entry_links_audit ON knowledge.entry_links
GO
-- [547] knowledge.tr_entry_links_audit (TRIGGER)
ALTER TRIGGER [knowledge].[tr_entry_links_audit] ON [knowledge].[entry_links]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('entry_links', 'knowledge', @operation, CURRENT_USER)
    END
GO

-- [100] knowledge.tr_entry_ratings_audit ON knowledge.entry_ratings
GO
-- [548] knowledge.tr_entry_ratings_audit (TRIGGER)
ALTER TRIGGER [knowledge].[tr_entry_ratings_audit] ON [knowledge].[entry_ratings]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('entry_ratings', 'knowledge', @operation, CURRENT_USER)
    END
GO

-- [101] knowledge.tr_meeting_actions_audit ON knowledge.meeting_actions
GO
-- [549] knowledge.tr_meeting_actions_audit (TRIGGER)
ALTER TRIGGER [knowledge].[tr_meeting_actions_audit] ON [knowledge].[meeting_actions]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('meeting_actions', 'knowledge', @operation, CURRENT_USER)
    END
GO

-- [102] knowledge.tr_meeting_agenda_items_audit ON knowledge.meeting_agenda_items
GO
-- [550] knowledge.tr_meeting_agenda_items_audit (TRIGGER)
ALTER TRIGGER [knowledge].[tr_meeting_agenda_items_audit] ON [knowledge].[meeting_agenda_items]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('meeting_agenda_items', 'knowledge', @operation, CURRENT_USER)
    END
GO

-- [103] knowledge.tr_meeting_agreements_audit ON knowledge.meeting_agreements
GO
-- [551] knowledge.tr_meeting_agreements_audit (TRIGGER)
ALTER TRIGGER [knowledge].[tr_meeting_agreements_audit] ON [knowledge].[meeting_agreements]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('meeting_agreements', 'knowledge', @operation, CURRENT_USER)
    END
GO

-- [104] knowledge.tr_meeting_attendees_audit ON knowledge.meeting_attendees
GO
-- [552] knowledge.tr_meeting_attendees_audit (TRIGGER)
ALTER TRIGGER [knowledge].[tr_meeting_attendees_audit] ON [knowledge].[meeting_attendees]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('meeting_attendees', 'knowledge', @operation, CURRENT_USER)
    END
GO

-- [105] knowledge.tr_meeting_links_audit ON knowledge.meeting_links
GO
-- [553] knowledge.tr_meeting_links_audit (TRIGGER)
ALTER TRIGGER [knowledge].[tr_meeting_links_audit] ON [knowledge].[meeting_links]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('meeting_links', 'knowledge', @operation, CURRENT_USER)
    END
GO

-- [106] knowledge.tr_meeting_templates_audit ON knowledge.meeting_templates
GO
-- [554] knowledge.tr_meeting_templates_audit (TRIGGER)
ALTER TRIGGER [knowledge].[tr_meeting_templates_audit] ON [knowledge].[meeting_templates]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('meeting_templates', 'knowledge', @operation, CURRENT_USER)
    END
GO

-- [107] knowledge.tr_meetings_audit ON knowledge.meetings
GO
-- [555] knowledge.tr_meetings_audit (TRIGGER)
ALTER TRIGGER [knowledge].[tr_meetings_audit] ON [knowledge].[meetings]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('meetings', 'knowledge', @operation, CURRENT_USER)
    END
GO

-- [108] knowledge.tr_taxonomy_audit ON knowledge.taxonomy
GO
-- [556] knowledge.tr_taxonomy_audit (TRIGGER)
ALTER TRIGGER [knowledge].[tr_taxonomy_audit] ON [knowledge].[taxonomy]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('taxonomy', 'knowledge', @operation, CURRENT_USER)
    END
GO

-- [109] knowledge.tr_template_agenda_items_audit ON knowledge.template_agenda_items
GO
-- [557] knowledge.tr_template_agenda_items_audit (TRIGGER)
ALTER TRIGGER [knowledge].[tr_template_agenda_items_audit] ON [knowledge].[template_agenda_items]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('template_agenda_items', 'knowledge', @operation, CURRENT_USER)
    END
GO

-- [110] logistics.tr_container_tracking_audit ON logistics.container_tracking
GO
-- [572] logistics.tr_container_tracking_audit (TRIGGER)
ALTER TRIGGER [logistics].[tr_container_tracking_audit] ON [logistics].[container_tracking]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('container_tracking', 'logistics', @operation, CURRENT_USER)
    END
GO

-- [111] logistics.tr_delivery_schedules_audit ON logistics.delivery_schedules
GO
-- [573] logistics.tr_delivery_schedules_audit (TRIGGER)
ALTER TRIGGER [logistics].[tr_delivery_schedules_audit] ON [logistics].[delivery_schedules]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('delivery_schedules', 'logistics', @operation, CURRENT_USER)
    END
GO

-- [112] logistics.tr_finished_goods_inventory_audit ON logistics.finished_goods_inventory
GO
-- [574] logistics.tr_finished_goods_inventory_audit (TRIGGER)
ALTER TRIGGER [logistics].[tr_finished_goods_inventory_audit] ON [logistics].[finished_goods_inventory]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('finished_goods_inventory', 'logistics', @operation, CURRENT_USER)
    END
GO

-- [113] logistics.tr_packing_lists_audit ON logistics.packing_lists
GO
-- [575] logistics.tr_packing_lists_audit (TRIGGER)
ALTER TRIGGER [logistics].[tr_packing_lists_audit] ON [logistics].[packing_lists]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('packing_lists', 'logistics', @operation, CURRENT_USER)
    END
GO

-- [114] logistics.tr_picking_orders_audit ON logistics.picking_orders
GO
-- [576] logistics.tr_picking_orders_audit (TRIGGER)
ALTER TRIGGER [logistics].[tr_picking_orders_audit] ON [logistics].[picking_orders]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('picking_orders', 'logistics', @operation, CURRENT_USER)
    END
GO

-- [115] logistics.tr_returns_audit ON logistics.returns
GO
-- [577] logistics.tr_returns_audit (TRIGGER)
ALTER TRIGGER [logistics].[tr_returns_audit] ON [logistics].[returns]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('returns', 'logistics', @operation, CURRENT_USER)
    END
GO

-- [116] logistics.tr_shipment_lines_audit ON logistics.shipment_lines
GO
-- [578] logistics.tr_shipment_lines_audit (TRIGGER)
ALTER TRIGGER [logistics].[tr_shipment_lines_audit] ON [logistics].[shipment_lines]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('shipment_lines', 'logistics', @operation, CURRENT_USER)
    END
GO

-- [117] logistics.tr_shipment_orders_audit ON logistics.shipment_orders
GO
-- [579] logistics.tr_shipment_orders_audit (TRIGGER)
ALTER TRIGGER [logistics].[tr_shipment_orders_audit] ON [logistics].[shipment_orders]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('shipment_orders', 'logistics', @operation, CURRENT_USER)
    END
GO

-- [118] logistics.tr_shipments_v2_audit ON logistics.shipments_v2
GO
-- [580] logistics.tr_shipments_v2_audit (TRIGGER)
ALTER TRIGGER [logistics].[tr_shipments_v2_audit] ON [logistics].[shipments_v2]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('shipments_v2', 'logistics', @operation, CURRENT_USER)
    END
GO

-- [119] logistics.tr_stock_inventory_audit ON logistics.stock_inventory
GO
-- [581] logistics.tr_stock_inventory_audit (TRIGGER)
ALTER TRIGGER [logistics].[tr_stock_inventory_audit] ON [logistics].[stock_inventory]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('stock_inventory', 'logistics', @operation, CURRENT_USER)
    END
GO

-- [120] logistics.tr_warehouse_locations_audit ON logistics.warehouse_locations
GO
-- [582] logistics.tr_warehouse_locations_audit (TRIGGER)
ALTER TRIGGER [logistics].[tr_warehouse_locations_audit] ON [logistics].[warehouse_locations]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('warehouse_locations', 'logistics', @operation, CURRENT_USER)
    END
GO

-- [121] maintenance.tr_approval_comments_audit ON maintenance.approval_comments
GO
-- [594] maintenance.tr_approval_comments_audit (TRIGGER)
ALTER TRIGGER [maintenance].[tr_approval_comments_audit] ON [maintenance].[approval_comments]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'approval_comments', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [122] maintenance.tr_approval_proposals_audit ON maintenance.approval_proposals
GO
-- [595] maintenance.tr_approval_proposals_audit (TRIGGER)
ALTER TRIGGER [maintenance].[tr_approval_proposals_audit] ON [maintenance].[approval_proposals]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'approval_proposals', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [123] maintenance.tr_asset_condition_assessments_audit ON maintenance.asset_condition_assessments
GO
-- [596] maintenance.tr_asset_condition_assessments_audit (TRIGGER)
ALTER TRIGGER [maintenance].[tr_asset_condition_assessments_audit] ON [maintenance].[asset_condition_assessments]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = (SELECT TOP 1 id FROM inserted UNION ALL SELECT TOP 1 id FROM deleted)
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'asset_condition_assessments', ISNULL(@id, 0), @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [124] maintenance.tr_asset_register_audit ON maintenance.asset_register
GO
-- [597] maintenance.tr_asset_register_audit (TRIGGER)
ALTER TRIGGER [maintenance].[tr_asset_register_audit] ON [maintenance].[asset_register]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = (SELECT TOP 1 id FROM inserted UNION ALL SELECT TOP 1 id FROM deleted)
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'asset_register', ISNULL(@id, 0), @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [125] maintenance.TR_audit_append_only_update ON maintenance.audit_ledger
GO
-- Nuevo trigger: permite solo escritura del hash, bloquea todo lo dem??s
ALTER TRIGGER [maintenance].[TR_audit_append_only_update]
ON maintenance.audit_ledger
INSTEAD OF UPDATE
AS
BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

    SET NOCOUNT ON;

    -- Permitir SOLO la escritura del integrity_hash cuando pasa de NULL a valor
    IF EXISTS (
        SELECT 1 FROM inserted i
        INNER JOIN deleted d ON i.id = d.id
        WHERE d.integrity_hash IS NULL AND i.integrity_hash IS NOT NULL
          AND i.table_name    = d.table_name
          AND i.record_id     = d.record_id
          AND i.action        = d.action
          AND i.performed_by  = d.performed_by
          AND i.performed_at  = d.performed_at
    )
    AND NOT EXISTS (
        SELECT 1 FROM inserted i
        INNER JOIN deleted d ON i.id = d.id
        WHERE d.integrity_hash IS NOT NULL  -- ya ten??a hash, intento de reescritura
           OR i.table_name    <> d.table_name
           OR i.record_id     <> d.record_id
           OR i.action        <> d.action
           OR i.performed_by  <> d.performed_by
    )
    BEGIN
        -- Solo actualizar el campo hash
        UPDATE al
        SET al.integrity_hash = i.integrity_hash
        FROM maintenance.audit_ledger al
        INNER JOIN inserted i ON al.id = i.id;
    END
    ELSE
    BEGIN
        RAISERROR(N'Error: audit_ledger es APPEND ONLY. Solo se permite auto-c??lculo de hash inicial. Requisito constitucional.', 16, 1);
    END
END;
GO

-- [126] maintenance.TR_audit_hash_on_insert ON maintenance.audit_ledger
GO
ALTER TRIGGER [maintenance].[TR_audit_hash_on_insert]
ON maintenance.audit_ledger
AFTER INSERT
AS
BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

    SET NOCOUNT ON;
    UPDATE al
    SET al.integrity_hash = HASHBYTES('SHA2_256',
        CAST(al.id AS NVARCHAR(36)) + '|' +
        al.table_name + '|' +
        CAST(al.record_id AS NVARCHAR(36)) + '|' +
        al.action + '|' +
        ISNULL(al.old_values, N'') + '|' +
        ISNULL(al.new_values, N'') + '|' +
        CAST(al.performed_by AS NVARCHAR(36)) + '|' +
        CONVERT(NVARCHAR(30), al.performed_at, 126)
    )
    FROM maintenance.audit_ledger al
    INNER JOIN inserted i ON al.id = i.id;
END;
GO

-- [127] maintenance.tr_audit_ledger_audit ON maintenance.audit_ledger
GO
-- [598] maintenance.tr_audit_ledger_audit (TRIGGER)
ALTER TRIGGER [maintenance].[tr_audit_ledger_audit] ON [maintenance].[audit_ledger]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'audit_ledger', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [128] maintenance.TR_audit_ledger_modified_at ON maintenance.audit_ledger
GO
ALTER TRIGGER [maintenance].[TR_audit_ledger_modified_at] ON [maintenance].[audit_ledger] AFTER UPDATE AS
BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [maintenance].[audit_ledger] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END
GO

-- [129] maintenance.TR_audit_no_delete ON maintenance.audit_ledger
GO
-- Trigger: No se permite DELETE en el ledger de auditoria
ALTER TRIGGER [maintenance].[TR_audit_no_delete]
ON maintenance.audit_ledger
INSTEAD OF DELETE
AS
BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

    SET NOCOUNT ON;
    RAISERROR(N'Error: audit_ledger es APPEND ONLY. No se permiten eliminaciones. Requisito constitucional.', 16, 1);
END;
GO

-- [130] maintenance.tr_bd_alerts_audit ON maintenance.bd_alerts
GO
-- [599] maintenance.tr_bd_alerts_audit (TRIGGER)
ALTER TRIGGER [maintenance].[tr_bd_alerts_audit] ON [maintenance].[bd_alerts]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = (SELECT TOP 1 id FROM inserted UNION ALL SELECT TOP 1 id FROM deleted)
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'bd_alerts', ISNULL(@id, 0), @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [131] maintenance.tr_calibration_instruments_audit ON maintenance.calibration_instruments
GO
-- [600] maintenance.tr_calibration_instruments_audit (TRIGGER)
ALTER TRIGGER [maintenance].[tr_calibration_instruments_audit] ON [maintenance].[calibration_instruments]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'calibration_instruments', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [132] maintenance.tr_cell_assignments_audit ON maintenance.cell_assignments
GO
-- [601] maintenance.tr_cell_assignments_audit (TRIGGER)
ALTER TRIGGER [maintenance].[tr_cell_assignments_audit] ON [maintenance].[cell_assignments]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'cell_assignments', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [133] maintenance.tr_checklist_executions_audit ON maintenance.checklist_executions
GO
-- [602] maintenance.tr_checklist_executions_audit (TRIGGER)
ALTER TRIGGER [maintenance].[tr_checklist_executions_audit] ON [maintenance].[checklist_executions]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'checklist_executions', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [134] maintenance.tr_checklist_responses_audit ON maintenance.checklist_responses
GO
-- [603] maintenance.tr_checklist_responses_audit (TRIGGER)
ALTER TRIGGER [maintenance].[tr_checklist_responses_audit] ON [maintenance].[checklist_responses]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'checklist_responses', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [135] maintenance.tr_checklist_template_items_audit ON maintenance.checklist_template_items
GO
-- [604] maintenance.tr_checklist_template_items_audit (TRIGGER)
ALTER TRIGGER [maintenance].[tr_checklist_template_items_audit] ON [maintenance].[checklist_template_items]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'checklist_template_items', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [136] maintenance.tr_checklist_templates_audit ON maintenance.checklist_templates
GO
-- [605] maintenance.tr_checklist_templates_audit (TRIGGER)
ALTER TRIGGER [maintenance].[tr_checklist_templates_audit] ON [maintenance].[checklist_templates]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'checklist_templates', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [137] maintenance.tr_cnc_programs_audit ON maintenance.cnc_programs
GO
-- [606] maintenance.tr_cnc_programs_audit (TRIGGER)
ALTER TRIGGER [maintenance].[tr_cnc_programs_audit] ON [maintenance].[cnc_programs]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'cnc_programs', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [138] maintenance.tr_component_cannibalism_audit ON maintenance.component_cannibalism
GO
-- [607] maintenance.tr_component_cannibalism_audit (TRIGGER)
ALTER TRIGGER [maintenance].[tr_component_cannibalism_audit] ON [maintenance].[component_cannibalism]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'component_cannibalism', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [139] maintenance.tr_component_lifecycle_log_audit ON maintenance.component_lifecycle_log
GO
-- [608] maintenance.tr_component_lifecycle_log_audit (TRIGGER)
ALTER TRIGGER [maintenance].[tr_component_lifecycle_log_audit] ON [maintenance].[component_lifecycle_log]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'component_lifecycle_log', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [140] maintenance.tr_component_price_history_audit ON maintenance.component_price_history
GO
-- [609] maintenance.tr_component_price_history_audit (TRIGGER)
ALTER TRIGGER [maintenance].[tr_component_price_history_audit] ON [maintenance].[component_price_history]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'component_price_history', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [141] maintenance.tr_die_checklist_items_audit ON maintenance.die_checklist_items
GO
-- [610] maintenance.tr_die_checklist_items_audit (TRIGGER)
ALTER TRIGGER [maintenance].[tr_die_checklist_items_audit] ON [maintenance].[die_checklist_items]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'die_checklist_items', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [142] maintenance.tr_document_templates_audit ON maintenance.document_templates
GO
-- [611] maintenance.tr_document_templates_audit (TRIGGER)
ALTER TRIGGER [maintenance].[tr_document_templates_audit] ON [maintenance].[document_templates]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'document_templates', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [143] maintenance.tr_documents_audit ON maintenance.documents
GO
-- [612] maintenance.tr_documents_audit (TRIGGER)
ALTER TRIGGER [maintenance].[tr_documents_audit] ON [maintenance].[documents]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'documents', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [144] maintenance.tr_emergency_codes_audit ON maintenance.emergency_codes
GO
-- [613] maintenance.tr_emergency_codes_audit (TRIGGER)
ALTER TRIGGER [maintenance].[tr_emergency_codes_audit] ON [maintenance].[emergency_codes]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'emergency_codes', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [145] maintenance.tr_file_submissions_audit ON maintenance.file_submissions
GO
-- [614] maintenance.tr_file_submissions_audit (TRIGGER)
ALTER TRIGGER [maintenance].[tr_file_submissions_audit] ON [maintenance].[file_submissions]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'file_submissions', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [146] maintenance.tr_him_approvals_audit ON maintenance.him_approvals
GO
-- [615] maintenance.tr_him_approvals_audit (TRIGGER)
ALTER TRIGGER [maintenance].[tr_him_approvals_audit] ON [maintenance].[him_approvals]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'him_approvals', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [147] maintenance.tr_him_document_versions_audit ON maintenance.him_document_versions
GO
-- [616] maintenance.tr_him_document_versions_audit (TRIGGER)
ALTER TRIGGER [maintenance].[tr_him_document_versions_audit] ON [maintenance].[him_document_versions]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = (SELECT TOP 1 id FROM inserted UNION ALL SELECT TOP 1 id FROM deleted)
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'him_document_versions', ISNULL(@id, 0), @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [148] maintenance.tr_him_interventions_audit ON maintenance.him_interventions
GO
-- [617] maintenance.tr_him_interventions_audit (TRIGGER)
ALTER TRIGGER [maintenance].[tr_him_interventions_audit] ON [maintenance].[him_interventions]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'him_interventions', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [149] maintenance.tr_him_verifications_audit ON maintenance.him_verifications
GO
-- [618] maintenance.tr_him_verifications_audit (TRIGGER)
ALTER TRIGGER [maintenance].[tr_him_verifications_audit] ON [maintenance].[him_verifications]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'him_verifications', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [150] maintenance.tr_incident_rca_analysis_audit ON maintenance.incident_rca_analysis
GO
-- [619] maintenance.tr_incident_rca_analysis_audit (TRIGGER)
ALTER TRIGGER [maintenance].[tr_incident_rca_analysis_audit] ON [maintenance].[incident_rca_analysis]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'incident_rca_analysis', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [151] maintenance.tr_incident_rca_nodes_audit ON maintenance.incident_rca_nodes
GO
-- [620] maintenance.tr_incident_rca_nodes_audit (TRIGGER)
ALTER TRIGGER [maintenance].[tr_incident_rca_nodes_audit] ON [maintenance].[incident_rca_nodes]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'incident_rca_nodes', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [152] maintenance.tr_inventory_cycle_counts_audit ON maintenance.inventory_cycle_counts
GO
-- [621] maintenance.tr_inventory_cycle_counts_audit (TRIGGER)
ALTER TRIGGER [maintenance].[tr_inventory_cycle_counts_audit] ON [maintenance].[inventory_cycle_counts]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'inventory_cycle_counts', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [153] maintenance.tr_iot_heartbeats_audit ON maintenance.iot_heartbeats
GO
-- [622] maintenance.tr_iot_heartbeats_audit (TRIGGER)
ALTER TRIGGER [maintenance].[tr_iot_heartbeats_audit] ON [maintenance].[iot_heartbeats]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'iot_heartbeats', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [154] maintenance.tr_machine_calibrations_audit ON maintenance.machine_calibrations
GO
-- [623] maintenance.tr_machine_calibrations_audit (TRIGGER)
ALTER TRIGGER [maintenance].[tr_machine_calibrations_audit] ON [maintenance].[machine_calibrations]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'machine_calibrations', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [155] maintenance.tr_machine_maintenance_log_audit ON maintenance.machine_maintenance_log
GO
-- [624] maintenance.tr_machine_maintenance_log_audit (TRIGGER)
ALTER TRIGGER [maintenance].[tr_machine_maintenance_log_audit] ON [maintenance].[machine_maintenance_log]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'machine_maintenance_log', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [156] maintenance.tr_machine_oee_snapshots_audit ON maintenance.machine_oee_snapshots
GO
-- [625] maintenance.tr_machine_oee_snapshots_audit (TRIGGER)
ALTER TRIGGER [maintenance].[tr_machine_oee_snapshots_audit] ON [maintenance].[machine_oee_snapshots]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'machine_oee_snapshots', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [157] maintenance.tr_maintenance_rules_audit ON maintenance.maintenance_rules
GO
-- [626] maintenance.tr_maintenance_rules_audit (TRIGGER)
ALTER TRIGGER [maintenance].[tr_maintenance_rules_audit] ON [maintenance].[maintenance_rules]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'maintenance_rules', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [158] maintenance.tr_maintenance_schedules_audit ON maintenance.maintenance_schedules
GO
ALTER TRIGGER [maintenance].[tr_maintenance_schedules_audit]
ON maintenance.maintenance_schedules
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

    SET NOCOUNT ON;
    DECLARE @op NVARCHAR(10) = CASE
        WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
        WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
        WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE'
    END
    IF @op IS NULL RETURN;  -- V412 guard defensivo
;
    INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
    VALUES (N'maintenance_schedules', N'maintenance', @op, SYSTEM_USER);
END
GO

-- [159] maintenance.tr_maintenance_task_standards_audit ON maintenance.maintenance_task_standards
GO
-- [627] maintenance.tr_maintenance_task_standards_audit (TRIGGER)
ALTER TRIGGER [maintenance].[tr_maintenance_task_standards_audit] ON [maintenance].[maintenance_task_standards]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'maintenance_task_standards', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [160] maintenance.tr_manufacturing_orders_audit ON maintenance.manufacturing_orders
GO
-- [628] maintenance.tr_manufacturing_orders_audit (TRIGGER)
ALTER TRIGGER [maintenance].[tr_manufacturing_orders_audit] ON [maintenance].[manufacturing_orders]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'manufacturing_orders', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [161] maintenance.tr_material_traceability_audit ON maintenance.material_traceability
GO
-- [629] maintenance.tr_material_traceability_audit (TRIGGER)
ALTER TRIGGER [maintenance].[tr_material_traceability_audit] ON [maintenance].[material_traceability]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'material_traceability', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [162] maintenance.tr_oee_snapshots_audit ON maintenance.oee_snapshots
GO
-- [630] maintenance.tr_oee_snapshots_audit (TRIGGER)
ALTER TRIGGER [maintenance].[tr_oee_snapshots_audit] ON [maintenance].[oee_snapshots]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'oee_snapshots', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [163] maintenance.tr_of_component_phases_audit ON maintenance.of_component_phases
GO
-- [631] maintenance.tr_of_component_phases_audit (TRIGGER)
ALTER TRIGGER [maintenance].[tr_of_component_phases_audit] ON [maintenance].[of_component_phases]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'of_component_phases', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [164] maintenance.tr_of_components_audit ON maintenance.of_components
GO
-- [632] maintenance.tr_of_components_audit (TRIGGER)
ALTER TRIGGER [maintenance].[tr_of_components_audit] ON [maintenance].[of_components]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'of_components', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [165] maintenance.tr_of_incidents_audit ON maintenance.of_incidents
GO
-- [633] maintenance.tr_of_incidents_audit (TRIGGER)
ALTER TRIGGER [maintenance].[tr_of_incidents_audit] ON [maintenance].[of_incidents]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'of_incidents', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [166] maintenance.tr_of_time_sessions_audit ON maintenance.of_time_sessions
GO
-- [634] maintenance.tr_of_time_sessions_audit (TRIGGER)
ALTER TRIGGER [maintenance].[tr_of_time_sessions_audit] ON [maintenance].[of_time_sessions]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'of_time_sessions', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [167] maintenance.tr_phase_consumables_audit ON maintenance.phase_consumables
GO
-- [635] maintenance.tr_phase_consumables_audit (TRIGGER)
ALTER TRIGGER [maintenance].[tr_phase_consumables_audit] ON [maintenance].[phase_consumables]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'phase_consumables', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [168] maintenance.tr_phase_time_logs_audit ON maintenance.phase_time_logs
GO
-- [636] maintenance.tr_phase_time_logs_audit (TRIGGER)
ALTER TRIGGER [maintenance].[tr_phase_time_logs_audit] ON [maintenance].[phase_time_logs]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'phase_time_logs', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [169] maintenance.tr_predictive_alerts_audit ON maintenance.predictive_alerts
GO
-- [637] maintenance.tr_predictive_alerts_audit (TRIGGER)
ALTER TRIGGER [maintenance].[tr_predictive_alerts_audit] ON [maintenance].[predictive_alerts]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'predictive_alerts', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [170] maintenance.tr_purchase_order_drafts_audit ON maintenance.purchase_order_drafts
GO
-- [638] maintenance.tr_purchase_order_drafts_audit (TRIGGER)
ALTER TRIGGER [maintenance].[tr_purchase_order_drafts_audit] ON [maintenance].[purchase_order_drafts]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'purchase_order_drafts', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [171] maintenance.tr_quality_flags_audit ON maintenance.quality_flags
GO
-- [639] maintenance.tr_quality_flags_audit (TRIGGER)
ALTER TRIGGER [maintenance].[tr_quality_flags_audit] ON [maintenance].[quality_flags]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'quality_flags', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [172] maintenance.tr_sharpening_records_audit ON maintenance.sharpening_records
GO
-- [640] maintenance.tr_sharpening_records_audit (TRIGGER)
ALTER TRIGGER [maintenance].[tr_sharpening_records_audit] ON [maintenance].[sharpening_records]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'sharpening_records', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [173] maintenance.tr_spare_obsolescence_reviews_audit ON maintenance.spare_obsolescence_reviews
GO
-- [641] maintenance.tr_spare_obsolescence_reviews_audit (TRIGGER)
ALTER TRIGGER [maintenance].[tr_spare_obsolescence_reviews_audit] ON [maintenance].[spare_obsolescence_reviews]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'spare_obsolescence_reviews', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [174] maintenance.tr_spare_part_cost_entries_audit ON maintenance.spare_part_cost_entries
GO
-- [642] maintenance.tr_spare_part_cost_entries_audit (TRIGGER)
ALTER TRIGGER [maintenance].[tr_spare_part_cost_entries_audit] ON [maintenance].[spare_part_cost_entries]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'spare_part_cost_entries', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [175] maintenance.tr_spare_part_inventory_audit ON maintenance.spare_part_inventory
GO
-- [643] maintenance.tr_spare_part_inventory_audit (TRIGGER)
ALTER TRIGGER [maintenance].[tr_spare_part_inventory_audit] ON [maintenance].[spare_part_inventory]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'spare_part_inventory', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [176] maintenance.tr_spare_part_locations_audit ON maintenance.spare_part_locations
GO
-- [644] maintenance.tr_spare_part_locations_audit (TRIGGER)
ALTER TRIGGER [maintenance].[tr_spare_part_locations_audit] ON [maintenance].[spare_part_locations]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'spare_part_locations', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [177] maintenance.tr_spare_part_minimum_stock_audit ON maintenance.spare_part_minimum_stock
GO
-- [645] maintenance.tr_spare_part_minimum_stock_audit (TRIGGER)
ALTER TRIGGER [maintenance].[tr_spare_part_minimum_stock_audit] ON [maintenance].[spare_part_minimum_stock]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'spare_part_minimum_stock', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [178] maintenance.tr_spare_part_movements_audit ON maintenance.spare_part_movements
GO
-- [646] maintenance.tr_spare_part_movements_audit (TRIGGER)
ALTER TRIGGER [maintenance].[tr_spare_part_movements_audit] ON [maintenance].[spare_part_movements]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'spare_part_movements', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [179] maintenance.tr_stock_levels_audit ON maintenance.stock_levels
GO
-- [647] maintenance.tr_stock_levels_audit (TRIGGER)
ALTER TRIGGER [maintenance].[tr_stock_levels_audit] ON [maintenance].[stock_levels]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'stock_levels', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [180] maintenance.tr_stock_movements_audit ON maintenance.stock_movements
GO
-- [648] maintenance.tr_stock_movements_audit (TRIGGER)
ALTER TRIGGER [maintenance].[tr_stock_movements_audit] ON [maintenance].[stock_movements]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'stock_movements', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [181] maintenance.tr_subcontract_tracking_audit ON maintenance.subcontract_tracking
GO
-- [649] maintenance.tr_subcontract_tracking_audit (TRIGGER)
ALTER TRIGGER [maintenance].[tr_subcontract_tracking_audit] ON [maintenance].[subcontract_tracking]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'subcontract_tracking', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [182] maintenance.tr_task_queue_audit ON maintenance.task_queue
GO
-- [650] maintenance.tr_task_queue_audit (TRIGGER)
ALTER TRIGGER [maintenance].[tr_task_queue_audit] ON [maintenance].[task_queue]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'task_queue', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [183] maintenance.tr_wo_escalation_rules_audit ON maintenance.wo_escalation_rules
GO
-- [651] maintenance.tr_wo_escalation_rules_audit (TRIGGER)
ALTER TRIGGER [maintenance].[tr_wo_escalation_rules_audit] ON [maintenance].[wo_escalation_rules]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'wo_escalation_rules', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [184] maintenance.tr_work_cells_audit ON maintenance.work_cells
GO
-- [652] maintenance.tr_work_cells_audit (TRIGGER)
ALTER TRIGGER [maintenance].[tr_work_cells_audit] ON [maintenance].[work_cells]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'work_cells', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [185] maintenance.tr_work_order_components_audit ON maintenance.work_order_components
GO
-- [653] maintenance.tr_work_order_components_audit (TRIGGER)
ALTER TRIGGER [maintenance].[tr_work_order_components_audit] ON [maintenance].[work_order_components]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'work_order_components', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [186] maintenance.tr_work_order_operation_staff_audit ON maintenance.work_order_operation_staff
GO
-- [654] maintenance.tr_work_order_operation_staff_audit (TRIGGER)
ALTER TRIGGER [maintenance].[tr_work_order_operation_staff_audit] ON [maintenance].[work_order_operation_staff]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'work_order_operation_staff', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [187] maintenance.tr_work_order_operations_audit ON maintenance.work_order_operations
GO
-- [655] maintenance.tr_work_order_operations_audit (TRIGGER)
ALTER TRIGGER [maintenance].[tr_work_order_operations_audit] ON [maintenance].[work_order_operations]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'work_order_operations', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [188] maintenance.tr_work_orders_audit ON maintenance.work_orders
GO
-- [656] maintenance.tr_work_orders_audit (TRIGGER)
ALTER TRIGGER [maintenance].[tr_work_orders_audit] ON [maintenance].[work_orders]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'work_orders', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [189] maintenance.trg_mfg_orders_material_gate ON maintenance.manufacturing_orders
GO
ALTER TRIGGER [maintenance].[trg_mfg_orders_material_gate]
ON maintenance.manufacturing_orders
AFTER INSERT, UPDATE
AS
BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

    SET NOCOUNT ON;

    IF NOT EXISTS (
        SELECT 1
        FROM inserted i
        LEFT JOIN deleted d ON d.id = i.id
        WHERE i.status IN ('en_produccion','active')
          AND (d.id IS NULL OR d.status IS NULL OR d.status NOT IN ('en_produccion','active'))
    )
        RETURN;

    IF EXISTS (
        SELECT 1 FROM inserted i
        LEFT JOIN deleted d ON d.id = i.id
        WHERE i.status IN ('en_produccion','active')
          AND i.material_lot_id IS NULL
          AND (d.id IS NULL OR d.status IS NULL OR d.status NOT IN ('en_produccion','active'))
    )
    BEGIN
        DECLARE @msg_lot_mo NVARCHAR(1000) = N'BIBLIA MECANIZADOS Ley 2: no se puede iniciar mecanizado sin material_lot_id asignado en maintenance.manufacturing_orders.';
        ROLLBACK TRANSACTION;
        RAISERROR(@msg_lot_mo, 16, 1);
        RETURN;
    END

    IF EXISTS (
        SELECT 1
        FROM inserted i
        INNER JOIN materials.material_lots ml ON ml.id = i.material_lot_id
        LEFT JOIN deleted d ON d.id = i.id
        WHERE i.status IN ('en_produccion','active')
          AND (d.id IS NULL OR d.status IS NULL OR d.status NOT IN ('en_produccion','active'))
          AND (ml.hardness_hrc IS NULL
               OR ml.spectrometry_passed IS NULL
               OR ml.spectrometry_passed <> 1
               OR ml.status <> 'approved')
    )
    BEGIN
        DECLARE @msg_cert_mo NVARCHAR(1000) = N'BIBLIA MECANIZADOS Ley 2: el lote no cumple requisitos en maintenance.manufacturing_orders. Necesita HRC, spectrometry_passed=1 y status=approved.';
        ROLLBACK TRANSACTION;
        RAISERROR(@msg_cert_mo, 16, 1);
        RETURN;
    END

    INSERT INTO maintenance.audit_ledger
        (table_name, record_id, action, new_values, performed_by, performed_at,
         company_id, is_active, created_at, modified_at)
    SELECT
        'maintenance.manufacturing_orders',
        i.id,
        'MACHINING_GATE_PASSED',
        CONCAT(N'{"material_lot_id":"', CAST(i.material_lot_id AS NVARCHAR(36)), N'"}'),
        ISNULL(TRY_CAST(SESSION_CONTEXT(N'user_id') AS UNIQUEIDENTIFIER),
               CAST('00000000-0000-0000-0000-000000000000' AS UNIQUEIDENTIFIER)),
        SYSUTCDATETIME(),
        i.company_id,
        1,
        SYSUTCDATETIME(),
        SYSUTCDATETIME()
    FROM inserted i
    LEFT JOIN deleted d ON d.id = i.id
    WHERE i.status IN ('en_produccion','active')
      AND i.material_lot_id IS NOT NULL
      AND (d.id IS NULL OR d.status IS NULL OR d.status NOT IN ('en_produccion','active'));
END;
GO

-- [190] master.tr_asset_lifecycle_audit ON master.asset_lifecycle
GO
-- [721] master.tr_asset_lifecycle_audit (TRIGGER)
ALTER TRIGGER [master].[tr_asset_lifecycle_audit] ON [master].[asset_lifecycle]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('asset_lifecycle', 'master', @operation, CURRENT_USER)
    END
GO

-- [191] master.tr_coatings_audit ON master.coatings
GO
-- [722] master.tr_coatings_audit (TRIGGER)
ALTER TRIGGER [master].[tr_coatings_audit] ON [master].[coatings]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('coatings', 'master', @operation, CURRENT_USER)
    END
GO

-- [192] master.tr_component_price_history_audit ON master.component_price_history
GO
-- [723] master.tr_component_price_history_audit (TRIGGER)
ALTER TRIGGER [master].[tr_component_price_history_audit] ON [master].[component_price_history]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('component_price_history', 'master', @operation, CURRENT_USER)
    END
GO

-- [193] master.tr_component_suppliers_audit ON master.component_suppliers
GO
-- [724] master.tr_component_suppliers_audit (TRIGGER)
ALTER TRIGGER [master].[tr_component_suppliers_audit] ON [master].[component_suppliers]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('component_suppliers', 'master', @operation, CURRENT_USER)
    END
GO

-- [194] master.tr_currencies_audit ON master.currencies
GO
-- [725] master.tr_currencies_audit (TRIGGER)
ALTER TRIGGER [master].[tr_currencies_audit] ON [master].[currencies]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('currencies', 'master', @operation, CURRENT_USER)
    END
GO

-- [195] master.tr_entity_images_audit ON master.entity_images
GO
-- [726] master.tr_entity_images_audit (TRIGGER)
ALTER TRIGGER [master].[tr_entity_images_audit] ON [master].[entity_images]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('entity_images', 'master', @operation, CURRENT_USER)
    END
GO

-- [196] master.tr_locations_audit ON master.locations
GO
-- [727] master.tr_locations_audit (TRIGGER)
ALTER TRIGGER [master].[tr_locations_audit] ON [master].[locations]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('locations', 'master', @operation, CURRENT_USER)
    END
GO

-- [197] master.tr_machine_category_fields_audit ON master.machine_category_fields
GO
-- [728] master.tr_machine_category_fields_audit (TRIGGER)
ALTER TRIGGER [master].[tr_machine_category_fields_audit] ON [master].[machine_category_fields]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('machine_category_fields', 'master', @operation, CURRENT_USER)
    END
GO

-- [198] master.tr_machine_cost_breakdown_audit ON master.machine_cost_breakdown
GO
-- [729] master.tr_machine_cost_breakdown_audit (TRIGGER)
ALTER TRIGGER [master].[tr_machine_cost_breakdown_audit] ON [master].[machine_cost_breakdown]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('machine_cost_breakdown', 'master', @operation, CURRENT_USER)
    END
GO

-- [199] master.tr_machine_field_values_audit ON master.machine_field_values
GO
-- [730] master.tr_machine_field_values_audit (TRIGGER)
ALTER TRIGGER [master].[tr_machine_field_values_audit] ON [master].[machine_field_values]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('machine_field_values', 'master', @operation, CURRENT_USER)
    END
GO

-- [200] master.tr_machine_phase_assignments_audit ON master.machine_phase_assignments
GO
-- [731] master.tr_machine_phase_assignments_audit (TRIGGER)
ALTER TRIGGER [master].[tr_machine_phase_assignments_audit] ON [master].[machine_phase_assignments]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('machine_phase_assignments', 'master', @operation, CURRENT_USER)
    END
GO

-- [201] master.tr_machines_audit ON master.machines
GO
-- [732] master.tr_machines_audit (TRIGGER)
ALTER TRIGGER [master].[tr_machines_audit] ON [master].[machines]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('machines', 'master', @operation, CURRENT_USER)
    END
GO

-- [202] master.tr_manufacturing_phase_types_audit ON master.manufacturing_phase_types
GO
-- [733] master.tr_manufacturing_phase_types_audit (TRIGGER)
ALTER TRIGGER [master].[tr_manufacturing_phase_types_audit] ON [master].[manufacturing_phase_types]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('manufacturing_phase_types', 'master', @operation, CURRENT_USER)
    END
GO

-- [203] master.tr_materials_audit ON master.materials
GO
-- [734] master.tr_materials_audit (TRIGGER)
ALTER TRIGGER [master].[tr_materials_audit] ON [master].[materials]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('materials', 'master', @operation, CURRENT_USER)
    END
GO

-- [204] master.tr_mtm_standard_times_audit ON master.mtm_standard_times
GO
-- [735] master.tr_mtm_standard_times_audit (TRIGGER)
ALTER TRIGGER [master].[tr_mtm_standard_times_audit] ON [master].[mtm_standard_times]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('mtm_standard_times', 'master', @operation, CURRENT_USER)
    END
GO

-- [205] master.tr_normalized_components_audit ON master.normalized_components
GO
-- [736] master.tr_normalized_components_audit (TRIGGER)
ALTER TRIGGER [master].[tr_normalized_components_audit] ON [master].[normalized_components]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('normalized_components', 'master', @operation, CURRENT_USER)
    END
GO

-- [206] master.tr_pgo_expert_obsessions_audit ON master.pgo_expert_obsessions
GO
-- [737] master.tr_pgo_expert_obsessions_audit (TRIGGER)
ALTER TRIGGER [master].[tr_pgo_expert_obsessions_audit] ON [master].[pgo_expert_obsessions]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('pgo_expert_obsessions', 'master', @operation, CURRENT_USER)
    END
GO

-- [207] master.tr_pgo_pillars_audit ON master.pgo_pillars
GO
-- [738] master.tr_pgo_pillars_audit (TRIGGER)
ALTER TRIGGER [master].[tr_pgo_pillars_audit] ON [master].[pgo_pillars]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('pgo_pillars', 'master', @operation, CURRENT_USER)
    END
GO

-- [208] master.tr_press_adjustments_audit ON master.press_adjustments
GO
-- [739] master.tr_press_adjustments_audit (TRIGGER)
ALTER TRIGGER [master].[tr_press_adjustments_audit] ON [master].[press_adjustments]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('press_adjustments', 'master', @operation, CURRENT_USER)
    END
GO

-- [209] master.tr_press_setup_profiles_audit ON master.press_setup_profiles
GO
-- [740] master.tr_press_setup_profiles_audit (TRIGGER)
ALTER TRIGGER [master].[tr_press_setup_profiles_audit] ON [master].[press_setup_profiles]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('press_setup_profiles', 'master', @operation, CURRENT_USER)
    END
GO

-- [210] master.tr_supplier_services_audit ON master.supplier_services
GO
-- [741] master.tr_supplier_services_audit (TRIGGER)
ALTER TRIGGER [master].[tr_supplier_services_audit] ON [master].[supplier_services]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('supplier_services', 'master', @operation, CURRENT_USER)
    END
GO

-- [211] master.tr_suppliers_audit ON master.suppliers
GO
-- [742] master.tr_suppliers_audit (TRIGGER)
ALTER TRIGGER [master].[tr_suppliers_audit] ON [master].[suppliers]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('suppliers', 'master', @operation, CURRENT_USER)
    END
GO

-- [212] master.tr_units_of_measure_audit ON master.units_of_measure
GO
-- [743] master.tr_units_of_measure_audit (TRIGGER)
ALTER TRIGGER [master].[tr_units_of_measure_audit] ON [master].[units_of_measure]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('units_of_measure', 'master', @operation, CURRENT_USER)
    END
GO

-- [213] master.trg_machines_rate_history ON master.machines
GO
ALTER TRIGGER [master].[trg_machines_rate_history]
ON master.machines
AFTER UPDATE
AS
BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    -- Filtrar SOLO las filas donde machine_rate_eur_hour realmente cambiÃ³
    -- (JOIN inserted/deleted â€” cubre NULLâ†’valor, valorâ†’NULL, valorâ†’otroValor)
    IF NOT EXISTS (
        SELECT 1
        FROM inserted AS i
        INNER JOIN deleted AS d ON i.id = d.id
        WHERE (i.machine_rate_eur_hour <> d.machine_rate_eur_hour)
           OR (i.machine_rate_eur_hour IS NOT NULL AND d.machine_rate_eur_hour IS NULL)
           OR (i.machine_rate_eur_hour IS NULL     AND d.machine_rate_eur_hour IS NOT NULL)
    )
        RETURN;

    DECLARE @ahora      DATETIME2        = SYSUTCDATETIME();
    DECLARE @usuario_id UNIQUEIDENTIFIER = TRY_CAST(SESSION_CONTEXT(N'user_id') AS UNIQUEIDENTIFIER);

    -- Construir conjunto de mÃ¡quinas con cambio real de tarifa
    SELECT
        i.id                        AS machine_id,
        i.machine_rate_eur_hour     AS nueva_tarifa,
        d.machine_rate_eur_hour     AS tarifa_anterior,
        i.company_id                AS company_id
    INTO #cambios_tarifa
    FROM inserted AS i
    INNER JOIN deleted AS d ON i.id = d.id
    WHERE (i.machine_rate_eur_hour <> d.machine_rate_eur_hour)
       OR (i.machine_rate_eur_hour IS NOT NULL AND d.machine_rate_eur_hour IS NULL)
       OR (i.machine_rate_eur_hour IS NULL     AND d.machine_rate_eur_hour IS NOT NULL);

    BEGIN TRANSACTION;
    BEGIN TRY

        -- Cierre del perÃ­odo vigente con bloqueos de concurrencia
        -- UPDLOCK: evita que otro hilo lea y luego actualice la misma fila
        -- HOLDLOCK: mantiene el bloqueo hasta COMMIT (serializable a nivel de fila)
        -- ROWLOCK: granularidad mÃ­nima para evitar escalado a tabla
        UPDATE mrh
        SET mrh.effective_to = @ahora
        FROM master.machine_rate_history AS mrh WITH (UPDLOCK, HOLDLOCK, ROWLOCK)
        INNER JOIN #cambios_tarifa AS c ON mrh.machine_id = c.machine_id
        WHERE mrh.effective_to IS NULL;

        -- Apertura de nuevo perÃ­odo con la nueva tarifa
        INSERT INTO master.machine_rate_history
            (machine_id, rate_eur_hour, effective_from, effective_to, changed_by, change_reason)
        SELECT
            c.machine_id,
            ISNULL(c.nueva_tarifa, 0),
            @ahora,
            NULL,
            @usuario_id,
            N'Cambio automÃ¡tico detectado por trigger tras UPDATE en master.machines'
        FROM #cambios_tarifa AS c;

        -- AuditorÃ­a del cambio de tarifa en maintenance.audit_ledger (tabla real verificada)
        -- Columnas: table_name, record_id, action, new_values, performed_by, performed_at,
        --           company_id, is_active, created_at, modified_at
        INSERT INTO maintenance.audit_ledger
            (table_name, record_id, action, new_values, performed_by, performed_at,
             company_id, is_active, created_at, modified_at)
        SELECT
            'master.machines',
            c.machine_id,
            'RATE_CHANGED',
            CONCAT(
                '{"tarifa_anterior":', ISNULL(CAST(c.tarifa_anterior AS NVARCHAR(20)), 'null'),
                ',"nueva_tarifa":',   ISNULL(CAST(c.nueva_tarifa    AS NVARCHAR(20)), 'null'), '}'
            ),
            ISNULL(@usuario_id, '00000000-0000-0000-0000-000000000000'),
            @ahora,
            c.company_id,
            1,
            @ahora,
            @ahora
        FROM #cambios_tarifa AS c;

        -- Si no hay usuario en contexto, registrar evidencia adicional
        IF @usuario_id IS NULL
        BEGIN
            INSERT INTO maintenance.audit_ledger
                (table_name, record_id, action, new_values, performed_by, performed_at,
                 company_id, is_active, created_at, modified_at)
            SELECT
                'master.machines',
                c.machine_id,
                'RATE_CHANGE_WITHOUT_USER_CONTEXT',
                '{"alerta":"Cambio de tarifa sin SESSION_CONTEXT user_id definido"}',
                '00000000-0000-0000-0000-000000000000',
                @ahora,
                c.company_id,
                1,
                @ahora,
                @ahora
            FROM #cambios_tarifa AS c;
        END

        COMMIT TRANSACTION;

    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        DROP TABLE IF EXISTS #cambios_tarifa;
        THROW;
    END CATCH

    DROP TABLE IF EXISTS #cambios_tarifa;
END;
GO

-- [214] materials.trg_mlc_descuenta_stock ON materials.material_lot_consumption
GO
ALTER TRIGGER [materials].[trg_mlc_descuenta_stock]
ON materials.material_lot_consumption
AFTER INSERT
AS
BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    -- UPDLOCK + HOLDLOCK: serializa consumos concurrentes sobre el mismo lote.
    -- Sin esto, dos transacciones concurrentes podrian verificar el mismo saldo
    -- positivo y ambas pasar, generando stock negativo.
    IF EXISTS (
        SELECT 1
        FROM inserted AS i
        INNER JOIN materials.material_lots AS ml WITH (UPDLOCK, HOLDLOCK)
            ON ml.id = i.material_lot_id
        WHERE i.reverted = 0
          AND (ml.quantity_remaining - i.quantity_consumed) < 0
    )
    BEGIN
        -- FIX: RAISERROR en una sola linea, sin concatenacion '+' multi-linea
        RAISERROR(N'Stock insuficiente en el lote de material: quantity_remaining quedaria negativo. Verifique la cantidad disponible antes de registrar el consumo.', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END

    -- Descontar quantity_consumed de quantity_remaining.
    -- Si el stock llega a 0 y el lote estaba aprobado, marcarlo como 'consumed'.
    UPDATE ml
    SET
        ml.quantity_remaining = ml.quantity_remaining - i.quantity_consumed,
        ml.updated_at         = SYSUTCDATETIME(),
        ml.status             = CASE
                                    WHEN (ml.quantity_remaining - i.quantity_consumed) = 0
                                         AND ml.status = 'approved'
                                    THEN 'consumed'
                                    ELSE ml.status
                                END
    FROM materials.material_lots AS ml
    INNER JOIN inserted AS i ON ml.id = i.material_lot_id
    WHERE i.reverted = 0;

    -- Auditoria del consumo en maintenance.audit_ledger
    INSERT INTO maintenance.audit_ledger
        (table_name, record_id, action, new_values, performed_by, performed_at,
         company_id, is_active, created_at, modified_at)
    SELECT
        'materials.material_lots',
        i.material_lot_id,
        'STOCK_CONSUMED',
        CONCAT(
            '{"quantity_consumed":', CAST(i.quantity_consumed AS NVARCHAR(10)),
            ',"entity_type":"', i.consumed_in_entity_type,
            '","entity_id":"', CAST(i.consumed_in_entity_id AS NVARCHAR(36)), '"}'
        ),
        ISNULL(TRY_CAST(SESSION_CONTEXT(N'user_id') AS UNIQUEIDENTIFIER),
               '00000000-0000-0000-0000-000000000000'),
        SYSUTCDATETIME(),
        ml.company_id,
        1,
        SYSUTCDATETIME(),
        SYSUTCDATETIME()
    FROM inserted AS i
    INNER JOIN materials.material_lots AS ml ON ml.id = i.material_lot_id
    WHERE i.reverted = 0;
END;
GO

-- [215] migration.tr_audit_migration_renumbering_audit ON migration.audit_migration_renumbering
GO
-- [766] migration.tr_audit_migration_renumbering_audit (TRIGGER)
ALTER TRIGGER [migration].[tr_audit_migration_renumbering_audit] ON [migration].[audit_migration_renumbering]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('audit_migration_renumbering', 'migration', @operation, CURRENT_USER)
    END
GO

-- [216] migration.tr_flyway_migration_mapping_audit ON migration.flyway_migration_mapping
GO
-- [767] migration.tr_flyway_migration_mapping_audit (TRIGGER)
ALTER TRIGGER [migration].[tr_flyway_migration_mapping_audit] ON [migration].[flyway_migration_mapping]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('flyway_migration_mapping', 'migration', @operation, CURRENT_USER)
    END
GO

-- [217] migration.tr_rollback_commands_audit ON migration.rollback_commands
GO
-- [768] migration.tr_rollback_commands_audit (TRIGGER)
ALTER TRIGGER [migration].[tr_rollback_commands_audit] ON [migration].[rollback_commands]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('rollback_commands', 'migration', @operation, CURRENT_USER)
    END
GO

-- [218] nexus.tr_ai_training_datasets_audit ON nexus.ai_training_datasets
GO
-- [772] nexus.tr_ai_training_datasets_audit (TRIGGER)
ALTER TRIGGER [nexus].[tr_ai_training_datasets_audit] ON [nexus].[ai_training_datasets]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('ai_training_datasets', 'nexus', @operation, CURRENT_USER)
    END
GO

-- [219] nexus.tr_archive_policies_audit ON nexus.archive_policies
GO
-- [773] nexus.tr_archive_policies_audit (TRIGGER)
ALTER TRIGGER [nexus].[tr_archive_policies_audit] ON [nexus].[archive_policies]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('archive_policies', 'nexus', @operation, CURRENT_USER)
    END
GO

-- [220] nexus.tr_box_data_channels_audit ON nexus.box_data_channels
GO
-- [774] nexus.tr_box_data_channels_audit (TRIGGER)
ALTER TRIGGER [nexus].[tr_box_data_channels_audit] ON [nexus].[box_data_channels]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('box_data_channels', 'nexus', @operation, CURRENT_USER)
    END
GO

-- [221] nexus.tr_boxes_audit ON nexus.boxes
GO
-- [775] nexus.tr_boxes_audit (TRIGGER)
ALTER TRIGGER [nexus].[tr_boxes_audit] ON [nexus].[boxes]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('boxes', 'nexus', @operation, CURRENT_USER)
    END
GO

-- [222] nexus.tr_change_log_audit ON nexus.change_log
GO
-- [776] nexus.tr_change_log_audit (TRIGGER)
ALTER TRIGGER [nexus].[tr_change_log_audit] ON [nexus].[change_log]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('change_log', 'nexus', @operation, CURRENT_USER)
    END
GO

-- [223] nexus.tr_cost_imputations_audit ON nexus.cost_imputations
GO
-- [777] nexus.tr_cost_imputations_audit (TRIGGER)
ALTER TRIGGER [nexus].[tr_cost_imputations_audit] ON [nexus].[cost_imputations]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('cost_imputations', 'nexus', @operation, CURRENT_USER)
    END
GO

-- [224] nexus.tr_dead_letter_queue_audit ON nexus.dead_letter_queue
GO
-- [778] nexus.tr_dead_letter_queue_audit (TRIGGER)
ALTER TRIGGER [nexus].[tr_dead_letter_queue_audit] ON [nexus].[dead_letter_queue]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('dead_letter_queue', 'nexus', @operation, CURRENT_USER)
    END
GO

-- [225] nexus.tr_department_relations_history_audit ON nexus.department_relations_history
GO
-- [779] nexus.tr_department_relations_history_audit (TRIGGER)
ALTER TRIGGER [nexus].[tr_department_relations_history_audit] ON [nexus].[department_relations_history]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('department_relations_history', 'nexus', @operation, CURRENT_USER)
    END
GO

-- [226] nexus.tr_digital_asset_lifecycle_audit ON nexus.digital_asset_lifecycle
GO
-- [780] nexus.tr_digital_asset_lifecycle_audit (TRIGGER)
ALTER TRIGGER [nexus].[tr_digital_asset_lifecycle_audit] ON [nexus].[digital_asset_lifecycle]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('digital_asset_lifecycle', 'nexus', @operation, CURRENT_USER)
    END
GO

-- [227] nexus.tr_digital_thread_links_audit ON nexus.digital_thread_links
GO
-- [781] nexus.tr_digital_thread_links_audit (TRIGGER)
ALTER TRIGGER [nexus].[tr_digital_thread_links_audit] ON [nexus].[digital_thread_links]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('digital_thread_links', 'nexus', @operation, CURRENT_USER)
    END
GO

-- [228] nexus.tr_escalation_rules_audit ON nexus.escalation_rules
GO
-- [782] nexus.tr_escalation_rules_audit (TRIGGER)
ALTER TRIGGER [nexus].[tr_escalation_rules_audit] ON [nexus].[escalation_rules]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('escalation_rules', 'nexus', @operation, CURRENT_USER)
    END
GO

-- [229] nexus.tr_event_bus_archive_audit ON nexus.event_bus_archive
GO
-- [783] nexus.tr_event_bus_archive_audit (TRIGGER)
ALTER TRIGGER [nexus].[tr_event_bus_archive_audit] ON [nexus].[event_bus_archive]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('event_bus_archive', 'nexus', @operation, CURRENT_USER)
    END
GO

-- [230] nexus.tr_event_bus_audit ON nexus.event_bus
GO
-- [784] nexus.tr_event_bus_audit (TRIGGER)
ALTER TRIGGER [nexus].[tr_event_bus_audit] ON [nexus].[event_bus]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('event_bus', 'nexus', @operation, CURRENT_USER)
    END
GO

-- [231] nexus.tr_inbox_audit ON nexus.inbox
GO
-- [785] nexus.tr_inbox_audit (TRIGGER)
ALTER TRIGGER [nexus].[tr_inbox_audit] ON [nexus].[inbox]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('inbox', 'nexus', @operation, CURRENT_USER)
    END
GO

-- [232] nexus.tr_internal_service_orders_audit ON nexus.internal_service_orders
GO
-- [786] nexus.tr_internal_service_orders_audit (TRIGGER)
ALTER TRIGGER [nexus].[tr_internal_service_orders_audit] ON [nexus].[internal_service_orders]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('internal_service_orders', 'nexus', @operation, CURRENT_USER)
    END
GO

-- [233] nexus.tr_object_index_audit ON nexus.object_index
GO
-- [787] nexus.tr_object_index_audit (TRIGGER)
ALTER TRIGGER [nexus].[tr_object_index_audit] ON [nexus].[object_index]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('object_index', 'nexus', @operation, CURRENT_USER)
    END
GO

-- [234] nexus.tr_sidebar_items_audit ON nexus.sidebar_items
GO
-- [788] nexus.tr_sidebar_items_audit (TRIGGER)
ALTER TRIGGER [nexus].[tr_sidebar_items_audit] ON [nexus].[sidebar_items]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('sidebar_items', 'nexus', @operation, CURRENT_USER)
    END
GO

-- [235] nexus.tr_workflow_approvals_audit ON nexus.workflow_approvals
GO
-- [789] nexus.tr_workflow_approvals_audit (TRIGGER)
ALTER TRIGGER [nexus].[tr_workflow_approvals_audit] ON [nexus].[workflow_approvals]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('workflow_approvals', 'nexus', @operation, CURRENT_USER)
    END
GO

-- [236] nexus.tr_workflow_instances_audit ON nexus.workflow_instances
GO
-- [790] nexus.tr_workflow_instances_audit (TRIGGER)
ALTER TRIGGER [nexus].[tr_workflow_instances_audit] ON [nexus].[workflow_instances]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('workflow_instances', 'nexus', @operation, CURRENT_USER)
    END
GO

-- [237] nexus.tr_workflow_steps_audit ON nexus.workflow_steps
GO
-- [791] nexus.tr_workflow_steps_audit (TRIGGER)
ALTER TRIGGER [nexus].[tr_workflow_steps_audit] ON [nexus].[workflow_steps]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('workflow_steps', 'nexus', @operation, CURRENT_USER)
    END
GO

-- [238] nexus.tr_workflow_templates_audit ON nexus.workflow_templates
GO
-- [792] nexus.tr_workflow_templates_audit (TRIGGER)
ALTER TRIGGER [nexus].[tr_workflow_templates_audit] ON [nexus].[workflow_templates]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('workflow_templates', 'nexus', @operation, CURRENT_USER)
    END
GO

-- [239] procurement.tr_contract_price_list_audit ON procurement.contract_price_list
GO
-- [814] procurement.tr_contract_price_list_audit (TRIGGER)
ALTER TRIGGER [procurement].[tr_contract_price_list_audit] ON [procurement].[contract_price_list]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('contract_price_list', 'procurement', @operation, CURRENT_USER)
    END
GO

-- [240] procurement.tr_framework_contracts_audit ON procurement.framework_contracts
GO
-- [815] procurement.tr_framework_contracts_audit (TRIGGER)
ALTER TRIGGER [procurement].[tr_framework_contracts_audit] ON [procurement].[framework_contracts]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('framework_contracts', 'procurement', @operation, CURRENT_USER)
    END
GO

-- [241] procurement.tr_goods_receipt_lines_audit ON procurement.goods_receipt_lines
GO
-- [816] procurement.tr_goods_receipt_lines_audit (TRIGGER)
ALTER TRIGGER [procurement].[tr_goods_receipt_lines_audit] ON [procurement].[goods_receipt_lines]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('goods_receipt_lines', 'procurement', @operation, CURRENT_USER)
    END
GO

-- [242] procurement.tr_goods_receipts_audit ON procurement.goods_receipts
GO
-- [817] procurement.tr_goods_receipts_audit (TRIGGER)
ALTER TRIGGER [procurement].[tr_goods_receipts_audit] ON [procurement].[goods_receipts]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('goods_receipts', 'procurement', @operation, CURRENT_USER)
    END
GO

-- [243] procurement.tr_material_substitutions_audit ON procurement.material_substitutions
GO
-- [818] procurement.tr_material_substitutions_audit (TRIGGER)
ALTER TRIGGER [procurement].[tr_material_substitutions_audit] ON [procurement].[material_substitutions]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('material_substitutions', 'procurement', @operation, CURRENT_USER)
    END
GO

-- [244] procurement.tr_price_revision_formulas_audit ON procurement.price_revision_formulas
GO
-- [819] procurement.tr_price_revision_formulas_audit (TRIGGER)
ALTER TRIGGER [procurement].[tr_price_revision_formulas_audit] ON [procurement].[price_revision_formulas]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('price_revision_formulas', 'procurement', @operation, CURRENT_USER)
    END
GO

-- [245] procurement.tr_purchase_order_lines_audit ON procurement.purchase_order_lines
GO
-- [820] procurement.tr_purchase_order_lines_audit (TRIGGER)
ALTER TRIGGER [procurement].[tr_purchase_order_lines_audit] ON [procurement].[purchase_order_lines]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('purchase_order_lines', 'procurement', @operation, CURRENT_USER)
    END
GO

-- [246] procurement.tr_purchase_orders_audit ON procurement.purchase_orders
GO
-- [821] procurement.tr_purchase_orders_audit (TRIGGER)
ALTER TRIGGER [procurement].[tr_purchase_orders_audit] ON [procurement].[purchase_orders]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('purchase_orders', 'procurement', @operation, CURRENT_USER)
    END
GO

-- [247] procurement.tr_purchase_requisitions_audit ON procurement.purchase_requisitions
GO
-- [822] procurement.tr_purchase_requisitions_audit (TRIGGER)
ALTER TRIGGER [procurement].[tr_purchase_requisitions_audit] ON [procurement].[purchase_requisitions]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('purchase_requisitions', 'procurement', @operation, CURRENT_USER)
    END
GO

-- [248] procurement.tr_requisition_lines_audit ON procurement.requisition_lines
GO
-- [823] procurement.tr_requisition_lines_audit (TRIGGER)
ALTER TRIGGER [procurement].[tr_requisition_lines_audit] ON [procurement].[requisition_lines]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('requisition_lines', 'procurement', @operation, CURRENT_USER)
    END
GO

-- [249] procurement.tr_subcontract_certificates_audit ON procurement.subcontract_certificates
GO
-- [824] procurement.tr_subcontract_certificates_audit (TRIGGER)
ALTER TRIGGER [procurement].[tr_subcontract_certificates_audit] ON [procurement].[subcontract_certificates]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('subcontract_certificates', 'procurement', @operation, CURRENT_USER)
    END
GO

-- [250] procurement.tr_subcontract_orders_audit ON procurement.subcontract_orders
GO
-- [825] procurement.tr_subcontract_orders_audit (TRIGGER)
ALTER TRIGGER [procurement].[tr_subcontract_orders_audit] ON [procurement].[subcontract_orders]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('subcontract_orders', 'procurement', @operation, CURRENT_USER)
    END
GO

-- [251] procurement.tr_subcontract_shipments_audit ON procurement.subcontract_shipments
GO
-- [826] procurement.tr_subcontract_shipments_audit (TRIGGER)
ALTER TRIGGER [procurement].[tr_subcontract_shipments_audit] ON [procurement].[subcontract_shipments]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('subcontract_shipments', 'procurement', @operation, CURRENT_USER)
    END
GO

-- [252] procurement.tr_supplier_incidents_audit ON procurement.supplier_incidents
GO
-- [827] procurement.tr_supplier_incidents_audit (TRIGGER)
ALTER TRIGGER [procurement].[tr_supplier_incidents_audit] ON [procurement].[supplier_incidents]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('supplier_incidents', 'procurement', @operation, CURRENT_USER)
    END
GO

-- [253] procurement.tr_supplier_ratings_audit ON procurement.supplier_ratings
GO
-- [828] procurement.tr_supplier_ratings_audit (TRIGGER)
ALTER TRIGGER [procurement].[tr_supplier_ratings_audit] ON [procurement].[supplier_ratings]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('supplier_ratings', 'procurement', @operation, CURRENT_USER)
    END
GO

-- [254] procurement.tr_vendor_references_audit ON procurement.vendor_references
GO
-- [829] procurement.tr_vendor_references_audit (TRIGGER)
ALTER TRIGGER [procurement].[tr_vendor_references_audit] ON [procurement].[vendor_references]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('vendor_references', 'procurement', @operation, CURRENT_USER)
    END
GO

-- [255] production.tr_auto_header_config_audit ON production.auto_header_config
GO
-- [846] production.tr_auto_header_config_audit (TRIGGER)
ALTER TRIGGER [production].[tr_auto_header_config_audit] ON [production].[auto_header_config]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'auto_header_config', @id, @op, SYSTEM_USER, N'production')
        END
GO

-- [256] production.tr_demand_forecasts_audit ON production.demand_forecasts
GO
ALTER TRIGGER [production].[tr_demand_forecasts_audit] ON [production].[demand_forecasts] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = 'UPDATE';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = 'INSERT';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = 'DELETE';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT 'demand_forecasts', @op, SYSTEM_USER, 'production';
END
GO

-- [257] production.tr_downtime_events_audit ON production.downtime_events
GO
-- [847] production.tr_downtime_events_audit (TRIGGER)
ALTER TRIGGER [production].[tr_downtime_events_audit] ON [production].[downtime_events]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'downtime_events', @id, @op, SYSTEM_USER, N'production')
        END
GO

-- [258] production.tr_incident_quick_report_audit ON production.incident_quick_report
GO
-- [848] production.tr_incident_quick_report_audit (TRIGGER)
ALTER TRIGGER [production].[tr_incident_quick_report_audit] ON [production].[incident_quick_report]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'incident_quick_report', @id, @op, SYSTEM_USER, N'production')
        END
GO

-- [259] production.tr_material_scan_validations_audit ON production.material_scan_validations
GO
ALTER TRIGGER [production].[tr_material_scan_validations_audit] ON [production].[material_scan_validations] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = 'UPDATE';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = 'INSERT';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = 'DELETE';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT 'material_scan_validations', @op, SYSTEM_USER, 'production';
END
GO

-- [260] production.tr_micro_stops_audit ON production.micro_stops
GO
ALTER TRIGGER [production].[tr_micro_stops_audit] ON [production].[micro_stops] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = 'UPDATE';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = 'INSERT';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = 'DELETE';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT 'micro_stops', @op, SYSTEM_USER, 'production';
END
GO

-- [261] production.tr_operator_capacity_rules_audit ON production.operator_capacity_rules
GO
-- [849] production.tr_operator_capacity_rules_audit (TRIGGER)
ALTER TRIGGER [production].[tr_operator_capacity_rules_audit] ON [production].[operator_capacity_rules]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'operator_capacity_rules', @id, @op, SYSTEM_USER, N'production')
        END
GO

-- [262] production.tr_operator_instructions_audit ON production.operator_instructions
GO
ALTER TRIGGER [production].[tr_operator_instructions_audit] ON [production].[operator_instructions] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = 'UPDATE';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = 'INSERT';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = 'DELETE';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT 'operator_instructions', @op, SYSTEM_USER, 'production';
END
GO

-- [263] production.tr_operator_machine_sessions_audit ON production.operator_machine_sessions
GO
-- [850] production.tr_operator_machine_sessions_audit (TRIGGER)
ALTER TRIGGER [production].[tr_operator_machine_sessions_audit] ON [production].[operator_machine_sessions]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'operator_machine_sessions', @id, @op, SYSTEM_USER, N'production')
        END
GO

-- [264] production.tr_operator_movement_log_audit ON production.operator_movement_log
GO
ALTER TRIGGER [production].[tr_operator_movement_log_audit] ON [production].[operator_movement_log] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = 'UPDATE';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = 'INSERT';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = 'DELETE';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT 'operator_movement_log', @op, SYSTEM_USER, 'production';
END
GO

-- [265] production.tr_production_orders_audit ON production.production_orders
GO
ALTER TRIGGER [production].[tr_production_orders_audit] ON [production].[production_orders] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = 'UPDATE';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = 'INSERT';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = 'DELETE';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT 'production_orders', @op, SYSTEM_USER, 'production';
END
GO

-- [266] production.tr_production_runs_audit ON production.production_runs
GO
ALTER TRIGGER [production].[tr_production_runs_audit] ON [production].[production_runs] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = 'UPDATE';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = 'INSERT';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = 'DELETE';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT 'production_runs', @op, SYSTEM_USER, 'production';
END
GO

-- [267] production.TR_readiness_check_notify ON production.production_orders
GO
ALTER TRIGGER [production].[TR_readiness_check_notify]
ON production.production_orders
AFTER INSERT
AS
BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

    SET NOCOUNT ON;

    DECLARE @po_id UNIQUEIDENTIFIER;
    DECLARE @result NVARCHAR(MAX);
    DECLARE @company_id UNIQUEIDENTIFIER;

    DECLARE po_cursor CURSOR LOCAL FAST_FORWARD FOR
        SELECT id, company_id FROM inserted WHERE die_id IS NOT NULL;

    OPEN po_cursor;
    FETCH NEXT FROM po_cursor INTO @po_id, @company_id;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        EXEC production.sp_validate_production_readiness
            @production_order_id = @po_id,
            @result_json = @result OUTPUT;

        INSERT INTO maintenance.audit_ledger (
            id, company_id, table_name, record_id, action,
            new_values, performed_at, created_at, is_active
        ) VALUES (
            NEWID(), @company_id, 'production.production_orders', @po_id,
            'READINESS_CHECK', @result, SYSDATETIME(), SYSDATETIME(), 1
        );

        FETCH NEXT FROM po_cursor INTO @po_id, @company_id;
    END;

    CLOSE po_cursor;
    DEALLOCATE po_cursor;
END
GO

-- [268] production.tr_shift_handover_notes_audit ON production.shift_handover_notes
GO
ALTER TRIGGER [production].[tr_shift_handover_notes_audit] ON [production].[shift_handover_notes] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = 'UPDATE';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = 'INSERT';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = 'DELETE';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT 'shift_handover_notes', @op, SYSTEM_USER, 'production';
END
GO

-- [269] production.tr_shifts_audit ON production.shifts
GO
ALTER TRIGGER [production].[tr_shifts_audit] ON [production].[shifts] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = 'UPDATE';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = 'INSERT';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = 'DELETE';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT 'shifts', @op, SYSTEM_USER, 'production';
END
GO

-- [270] production.tr_smed_changeovers_audit ON production.smed_changeovers
GO
ALTER TRIGGER [production].[tr_smed_changeovers_audit] ON [production].[smed_changeovers] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = 'UPDATE';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = 'INSERT';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = 'DELETE';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT 'smed_changeovers', @op, SYSTEM_USER, 'production';
END
GO

-- [271] production.tr_smed_tasks_audit ON production.smed_tasks
GO
ALTER TRIGGER [production].[tr_smed_tasks_audit] ON [production].[smed_tasks] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = 'UPDATE';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = 'INSERT';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = 'DELETE';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT 'smed_tasks', @op, SYSTEM_USER, 'production';
END
GO

-- [272] production.tr_smed_template_steps_audit ON production.smed_template_steps
GO
ALTER TRIGGER [production].[tr_smed_template_steps_audit] ON [production].[smed_template_steps] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = 'UPDATE';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = 'INSERT';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = 'DELETE';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT 'smed_template_steps', @op, SYSTEM_USER, 'production';
END
GO

-- [273] production.tr_smed_templates_audit ON production.smed_templates
GO
ALTER TRIGGER [production].[tr_smed_templates_audit] ON [production].[smed_templates] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = 'UPDATE';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = 'INSERT';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = 'DELETE';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT 'smed_templates', @op, SYSTEM_USER, 'production';
END
GO

-- [274] production.tr_three_button_sessions_audit ON production.three_button_sessions
GO
-- [851] production.tr_three_button_sessions_audit (TRIGGER)
ALTER TRIGGER [production].[tr_three_button_sessions_audit] ON [production].[three_button_sessions]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'three_button_sessions', @id, @op, SYSTEM_USER, N'production')
        END
GO

-- [275] production.tr_time_entries_audit ON production.time_entries
GO
ALTER TRIGGER [production].[tr_time_entries_audit] ON [production].[time_entries] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = 'UPDATE';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = 'INSERT';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = 'DELETE';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT 'time_entries', @op, SYSTEM_USER, 'production';
END
GO

-- [276] production.tr_workcenters_audit ON production.workcenters
GO
ALTER TRIGGER [production].[tr_workcenters_audit] ON [production].[workcenters] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = 'UPDATE';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = 'INSERT';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = 'DELETE';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT 'workcenters', @op, SYSTEM_USER, 'production';
END
GO

-- [277] production.trg_oms_checkout_reason_enforcement ON production.operator_machine_sessions
GO
ALTER TRIGGER [production].[trg_oms_checkout_reason_enforcement]
ON production.operator_machine_sessions
AFTER UPDATE
AS
BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

    SET NOCOUNT ON;

    -- ----------------------------------------------------------------
    -- REGLA 1 (siempre, no solo cuando ended_at cambia):
    -- Bloquear cualquier UPDATE que deje la sesion con ended_at NOT NULL
    -- pero checkout_reason_id NULL.
    -- Cubre: cierre sin motivo + borrado manual de checkout_reason_id.
    -- ----------------------------------------------------------------
    IF EXISTS (
        SELECT 1
        FROM inserted i
        WHERE i.ended_at IS NOT NULL
          AND i.checkout_reason_id IS NULL
    )
    BEGIN
        -- FIX: RAISERROR en una sola linea
        RAISERROR(N'No se puede dejar una sesion cerrada sin motivo de cierre (checkout_reason_id). Use NORMAL_END para cierres de jornada normales.', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END

    -- ----------------------------------------------------------------
    -- REGLA 2: Si el motivo exige ACR y no tiene ACR -> alerta en
    -- maintenance.audit_ledger. No bloquea, solo registra.
    -- VERIFICADO: columnas canonicas de maintenance.audit_ledger.
    -- ----------------------------------------------------------------
    BEGIN TRY
        INSERT INTO maintenance.audit_ledger (
            table_name, record_id, action, new_values, performed_by,
            performed_at, company_id, is_active, created_at, modified_at
        )
        SELECT
            N'production.operator_machine_sessions',
            i.id,
            N'CHECKOUT_REASON_REQUIRES_ACR_PENDING',
            CONCAT(
                N'{"checkout_reason_id":"',   CAST(i.checkout_reason_id AS NVARCHAR(36)),
                N'","reason_code":"',          crc.code,
                N'","machine_id":"',           CAST(i.machine_id        AS NVARCHAR(36)),
                N'","operator_id":"',          ISNULL(CAST(i.operator_id AS NVARCHAR(36)), N'null'),
                N'","ended_at":"',             ISNULL(CONVERT(NVARCHAR(30), i.ended_at, 126), N'null'),
                N'"}'
            ),
            ISNULL(i.operator_id,
                   CAST('00000000-0000-0000-0000-000000000000' AS UNIQUEIDENTIFIER)),
            SYSUTCDATETIME(),
            i.company_id,
            1,
            SYSUTCDATETIME(),
            SYSUTCDATETIME()
        FROM inserted i
        INNER JOIN deleted d ON d.id = i.id
        INNER JOIN production.checkout_reason_codes crc
               ON crc.id = i.checkout_reason_id
        WHERE i.ended_at IS NOT NULL
          AND crc.requires_root_cause = 1
          AND i.root_cause_analysis_id IS NULL;
    END TRY
    BEGIN CATCH
        -- El fallo en la alerta no aborta el cierre de sesion
        PRINT N'ADVERTENCIA: Fallo al registrar alerta ACR en maintenance.audit_ledger: '
              + ERROR_MESSAGE();
    END CATCH;

    -- ----------------------------------------------------------------
    -- REGLA 3: Si el motivo genera senal predictiva â†’
    -- INSERT en production.predictive_signals_queue.
    -- ----------------------------------------------------------------
    BEGIN TRY
        INSERT INTO production.predictive_signals_queue (
            session_id,
            reason_code_id,
            machine_id,
            signal_timestamp,
            notes
        )
        SELECT
            i.id,
            i.checkout_reason_id,
            i.machine_id,
            i.ended_at,
            CONCAT(
                N'Senal predictiva generada al cerrar sesion. ',
                N'Codigo: ',    crc.code,
                N' | Categoria: ', crc.category,
                N' | Severidad: ', CAST(crc.severity AS NVARCHAR(2))
            )
        FROM inserted i
        INNER JOIN deleted d ON d.id = i.id
        INNER JOIN production.checkout_reason_codes crc
               ON crc.id = i.checkout_reason_id
        WHERE i.ended_at IS NOT NULL
          AND crc.generates_predictive_signal = 1;
    END TRY
    BEGIN CATCH
        -- No bloqueante: la senal predictiva es un enriquecimiento
        PRINT N'ADVERTENCIA: Fallo al encolar senal predictiva: ' + ERROR_MESSAGE();
    END CATCH;
END;
GO

-- [278] production.trg_oms_iluo_check ON production.operator_machine_sessions
GO
ALTER TRIGGER [production].[trg_oms_iluo_check]
ON production.operator_machine_sessions
AFTER INSERT
AS
BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

    SET NOCOUNT ON;

    -- -----------------------------------------------------------------------
    -- Leer contexto de sesion con proteccion frente a NULL.
    -- Bypass SOLO si security_level >= 5 Y bypass_reason esta presente.
    -- -----------------------------------------------------------------------
    DECLARE @security_level INT =
        CAST(ISNULL(SESSION_CONTEXT(N'security_level'), N'0') AS INT);

    DECLARE @bypass_reason NVARCHAR(500) =
        CAST(SESSION_CONTEXT(N'bypass_reason') AS NVARCHAR(500));

    IF @security_level >= 5 AND @bypass_reason IS NULL
    BEGIN
        -- FIX: RAISERROR en una sola linea
        RAISERROR(N'Bypass de ILUO requiere SESSION_CONTEXT(''bypass_reason''). Establezca el motivo antes de la operacion.', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END

    -- -----------------------------------------------------------------------
    -- Identificar violaciones en modo set-based (sin cursor).
    -- VERIFICADO: first_name + last_name (no full_name), asset_code (no machine_code).
    -- Solo procesar filas con requisito generico configurado (mir.id IS NOT NULL).
    -- -----------------------------------------------------------------------
    ;WITH violaciones AS (
        SELECT
            i.id                                                             AS session_id,
            i.operator_id,
            i.machine_id,
            i.company_id                                                     AS session_company_id,
            -- VERIFICADO: box00_adn.staff no tiene full_name
            s.first_name + N' ' + s.last_name                               AS operario_nombre,
            m.name                                                           AS maquina_nombre,
            -- VERIFICADO: columna real es asset_code
            m.asset_code                                                     AS maquina_codigo,
            mir.minimum_level                                                AS nivel_requerido
        FROM inserted                                    AS i
        INNER JOIN box00_adn.staff                       AS s   ON s.id  = i.operator_id
        INNER JOIN master.machines                       AS m   ON m.id  = i.machine_id
        LEFT  JOIN master.machine_iluo_requirements      AS mir ON mir.machine_id     = i.machine_id
                                                               AND mir.phase_type_id IS NULL
        WHERE mir.id IS NOT NULL
          AND dbo.fn_check_operator_iluo(i.operator_id, i.machine_id, NULL) = 0
    )
    SELECT *
    INTO #violaciones_ins
    FROM violaciones;

    IF EXISTS (SELECT 1 FROM #violaciones_ins)
    BEGIN
        -- ===================================================================
        -- RAMA A: Bypass autorizado por administrador con motivo documentado
        -- ===================================================================
        IF @security_level >= 5 AND @bypass_reason IS NOT NULL
        BEGIN
            -- Auditar cada violacion bypasseada en maintenance.audit_ledger
            INSERT INTO maintenance.audit_ledger (
                table_name, record_id, action, new_values, performed_by,
                performed_at, company_id, is_active, created_at, modified_at
            )
            SELECT
                N'production.operator_machine_sessions',
                v.session_id,
                N'ILUO_BYPASS_BY_ADMIN',
                N'{"operario":"'       + v.operario_nombre
                  + N'","maquina":"'      + v.maquina_nombre
                  + N'","asset_code":"'   + v.maquina_codigo
                  + N'","nivel_requerido":"' + v.nivel_requerido
                  + N'","bypass_reason":"' + @bypass_reason + N'"}',
                ISNULL(CAST(SESSION_CONTEXT(N'user_id') AS UNIQUEIDENTIFIER),
                       '00000000-0000-0000-0000-000000000000'),
                SYSUTCDATETIME(),
                v.session_company_id,
                1,
                SYSUTCDATETIME(),
                SYSUTCDATETIME()
            FROM #violaciones_ins AS v;

            -- FIX: subconsulta no permitida en PRINT, usar variable
            DECLARE @cnt_bypassed_ins INT = (SELECT COUNT(*) FROM #violaciones_ins);
            DECLARE @msg_audit_ins NVARCHAR(500) = N'  [AUDIT] Bypass ILUO registrado en maintenance.audit_ledger para ' + CAST(@cnt_bypassed_ins AS NVARCHAR(10)) + N' sesiones.';
            PRINT @msg_audit_ins;
        END
        ELSE
        BEGIN
            -- ===============================================================
            -- RAMA B: Bloqueo â€” auditar intento y revertir transaccion
            -- ===============================================================

            -- Auditar el intento bloqueado en maintenance.audit_ledger
            INSERT INTO maintenance.audit_ledger (
                table_name, record_id, action, new_values, performed_by,
                performed_at, company_id, is_active, created_at, modified_at
            )
            SELECT
                N'production.operator_machine_sessions',
                v.session_id,
                N'ILUO_BLOCKED',
                N'{"operario":"'       + v.operario_nombre
                  + N'","maquina":"'         + v.maquina_nombre
                  + N'","asset_code":"'      + v.maquina_codigo
                  + N'","nivel_requerido":"' + v.nivel_requerido + N'"}',
                ISNULL(CAST(SESSION_CONTEXT(N'user_id') AS UNIQUEIDENTIFIER),
                       '00000000-0000-0000-0000-000000000000'),
                SYSUTCDATETIME(),
                v.session_company_id,
                1,
                SYSUTCDATETIME(),
                SYSUTCDATETIME()
            FROM #violaciones_ins AS v;

            -- FIX: construir mensaje ANTES del RAISERROR, no como argumento concatenado
            DECLARE @msg_iluo_ins NVARCHAR(2000) =
                N'BLOQUEADO POR ILUO. Operarios sin nivel requerido: '
                + (
                    SELECT STRING_AGG(
                        v.operario_nombre
                        + N' en maquina ' + v.maquina_nombre
                        + N' (' + v.maquina_codigo + N')',
                        N'; '
                    )
                    FROM #violaciones_ins AS v
                  );
            SET @msg_iluo_ins = @msg_iluo_ins + N'. Contacte con RRHH para actualizar la cualificacion ILUO.';

            DROP TABLE IF EXISTS #violaciones_ins;

            ROLLBACK TRANSACTION;
            RAISERROR(@msg_iluo_ins, 16, 1);
            RETURN;
        END
    END

    DROP TABLE IF EXISTS #violaciones_ins;
END;
GO

-- [279] production.trg_oms_iluo_check_update ON production.operator_machine_sessions
GO
ALTER TRIGGER [production].[trg_oms_iluo_check_update]
ON production.operator_machine_sessions
AFTER UPDATE
AS
BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

    SET NOCOUNT ON;

    -- Ejecutar solo si operator_id fue modificado en alguna fila
    IF NOT UPDATE(operator_id)
        RETURN;

    -- -----------------------------------------------------------------------
    -- Contexto de sesion con proteccion frente a NULL
    -- -----------------------------------------------------------------------
    DECLARE @security_level INT =
        CAST(ISNULL(SESSION_CONTEXT(N'security_level'), N'0') AS INT);

    DECLARE @bypass_reason NVARCHAR(500) =
        CAST(SESSION_CONTEXT(N'bypass_reason') AS NVARCHAR(500));

    IF @security_level >= 5 AND @bypass_reason IS NULL
    BEGIN
        -- FIX: RAISERROR en una sola linea
        RAISERROR(N'Bypass de ILUO requiere SESSION_CONTEXT(''bypass_reason''). Establezca el motivo antes de la operacion.', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END

    -- -----------------------------------------------------------------------
    -- Identificar filas donde operator_id cambio y violan ILUO (set-based).
    -- VERIFICADO: first_name + last_name (no full_name), asset_code (no machine_code).
    -- -----------------------------------------------------------------------
    ;WITH violaciones AS (
        SELECT
            i.id                                                              AS session_id,
            i.operator_id,
            i.machine_id,
            i.company_id                                                      AS session_company_id,
            -- VERIFICADO: no full_name
            s.first_name + N' ' + s.last_name                                AS operario_nombre,
            m.name                                                            AS maquina_nombre,
            -- VERIFICADO: asset_code
            m.asset_code                                                      AS maquina_codigo,
            mir.minimum_level                                                 AS nivel_requerido
        FROM inserted                                     AS i
        INNER JOIN deleted                                AS d   ON d.id  = i.id
                                                               AND d.operator_id <> i.operator_id
        INNER JOIN box00_adn.staff                        AS s   ON s.id  = i.operator_id
        INNER JOIN master.machines                        AS m   ON m.id  = i.machine_id
        LEFT  JOIN master.machine_iluo_requirements       AS mir ON mir.machine_id     = i.machine_id
                                                                AND mir.phase_type_id IS NULL
        WHERE mir.id IS NOT NULL
          AND dbo.fn_check_operator_iluo(i.operator_id, i.machine_id, NULL) = 0
    )
    SELECT *
    INTO #violaciones_upd
    FROM violaciones;

    IF EXISTS (SELECT 1 FROM #violaciones_upd)
    BEGIN
        IF @security_level >= 5 AND @bypass_reason IS NOT NULL
        BEGIN
            -- Bypass autorizado: auditar en maintenance.audit_ledger
            INSERT INTO maintenance.audit_ledger (
                table_name, record_id, action, new_values, performed_by,
                performed_at, company_id, is_active, created_at, modified_at
            )
            SELECT
                N'production.operator_machine_sessions',
                v.session_id,
                N'ILUO_BYPASS_BY_ADMIN',
                N'{"operario":"'       + v.operario_nombre
                  + N'","maquina":"'         + v.maquina_nombre
                  + N'","asset_code":"'      + v.maquina_codigo
                  + N'","nivel_requerido":"' + v.nivel_requerido
                  + N'","bypass_reason":"'   + @bypass_reason
                  + N'","origin":"UPDATE"}',
                ISNULL(CAST(SESSION_CONTEXT(N'user_id') AS UNIQUEIDENTIFIER),
                       '00000000-0000-0000-0000-000000000000'),
                SYSUTCDATETIME(),
                v.session_company_id,
                1,
                SYSUTCDATETIME(),
                SYSUTCDATETIME()
            FROM #violaciones_upd AS v;
        END
        ELSE
        BEGIN
            -- Bloqueo: auditar y revertir
            INSERT INTO maintenance.audit_ledger (
                table_name, record_id, action, new_values, performed_by,
                performed_at, company_id, is_active, created_at, modified_at
            )
            SELECT
                N'production.operator_machine_sessions',
                v.session_id,
                N'ILUO_BLOCKED',
                N'{"operario":"'       + v.operario_nombre
                  + N'","maquina":"'         + v.maquina_nombre
                  + N'","asset_code":"'      + v.maquina_codigo
                  + N'","nivel_requerido":"' + v.nivel_requerido
                  + N'","origin":"UPDATE"}',
                ISNULL(CAST(SESSION_CONTEXT(N'user_id') AS UNIQUEIDENTIFIER),
                       '00000000-0000-0000-0000-000000000000'),
                SYSUTCDATETIME(),
                v.session_company_id,
                1,
                SYSUTCDATETIME(),
                SYSUTCDATETIME()
            FROM #violaciones_upd AS v;

            -- FIX: construir mensaje ANTES del RAISERROR
            DECLARE @msg_iluo_upd NVARCHAR(2000) =
                N'BLOQUEADO POR ILUO (UPDATE). Operarios sin nivel requerido: '
                + (
                    SELECT STRING_AGG(
                        v.operario_nombre
                        + N' en maquina ' + v.maquina_nombre
                        + N' (' + v.maquina_codigo + N')',
                        N'; '
                    )
                    FROM #violaciones_upd AS v
                  );
            SET @msg_iluo_upd = @msg_iluo_upd + N'. Contacte con RRHH para actualizar la cualificacion ILUO.';

            DROP TABLE IF EXISTS #violaciones_upd;

            ROLLBACK TRANSACTION;
            RAISERROR(@msg_iluo_upd, 16, 1);
            RETURN;
        END
    END

    DROP TABLE IF EXISTS #violaciones_upd;
END;
GO

-- [280] production.trg_prod_orders_material_gate ON production.production_orders
GO
ALTER TRIGGER [production].[trg_prod_orders_material_gate]
ON production.production_orders
AFTER INSERT, UPDATE
AS
BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

    SET NOCOUNT ON;

    -- Solo procesar filas que pasan a in_progress (transiciÃ³n o INSERT directo)
    IF NOT EXISTS (
        SELECT 1
        FROM inserted i
        LEFT JOIN deleted d ON d.id = i.id
        WHERE i.status IN ('en_produccion','active')
          AND (d.id IS NULL OR d.status IS NULL OR d.status NOT IN ('en_produccion','active'))
    )
        RETURN;

    -- VerificaciÃ³n (a): material_lot_id debe estar asignado
    IF EXISTS (
        SELECT 1 FROM inserted i
        LEFT JOIN deleted d ON d.id = i.id
        WHERE i.status IN ('en_produccion','active')
          AND i.material_lot_id IS NULL
          AND (d.id IS NULL OR d.status IS NULL OR d.status NOT IN ('en_produccion','active'))
    )
    BEGIN
        DECLARE @msg_lot NVARCHAR(1000) = N'BIBLIA MECANIZADOS Ley 2: no se puede iniciar mecanizado sin material_lot_id asignado en production.production_orders. Asigne un lote de material aprobado antes de cambiar status a en_produccion.';
        ROLLBACK TRANSACTION;
        RAISERROR(@msg_lot, 16, 1);
        RETURN;
    END

    -- VerificaciÃ³n (b): HRC, espectrometrÃ­a Y status='approved' en el lote
    IF EXISTS (
        SELECT 1
        FROM inserted i
        INNER JOIN materials.material_lots ml ON ml.id = i.material_lot_id
        LEFT JOIN deleted d ON d.id = i.id
        WHERE i.status IN ('en_produccion','active')
          AND (d.id IS NULL OR d.status IS NULL OR d.status NOT IN ('en_produccion','active'))
          AND (
              ml.hardness_hrc IS NULL
              OR ml.spectrometry_passed IS NULL
              OR ml.spectrometry_passed <> 1
              OR ml.status <> 'approved'
          )
    )
    BEGIN
        DECLARE @msg_cert NVARCHAR(1000) = N'BIBLIA MECANIZADOS Ley 2: el lote de material no cumple los requisitos de entrada. El lote debe tener hardness_hrc medido, spectrometry_passed=1 y status=approved antes del primer corte.';
        ROLLBACK TRANSACTION;
        RAISERROR(@msg_cert, 16, 1);
        RETURN;
    END

    -- AuditorÃ­a del gate aprobado
    INSERT INTO maintenance.audit_ledger
        (table_name, record_id, action, new_values, performed_by, performed_at,
         company_id, is_active, created_at, modified_at)
    SELECT
        'production.production_orders',
        i.id,
        'MACHINING_GATE_PASSED',
        CONCAT(N'{"material_lot_id":"', CAST(i.material_lot_id AS NVARCHAR(36)), N'"}'),
        ISNULL(TRY_CAST(SESSION_CONTEXT(N'user_id') AS UNIQUEIDENTIFIER),
               CAST('00000000-0000-0000-0000-000000000000' AS UNIQUEIDENTIFIER)),
        SYSUTCDATETIME(),
        i.company_id,
        1,
        SYSUTCDATETIME(),
        SYSUTCDATETIME()
    FROM inserted i
    LEFT JOIN deleted d ON d.id = i.id
    WHERE i.status IN ('en_produccion','active')
      AND i.material_lot_id IS NOT NULL
      AND (d.id IS NULL OR d.status IS NULL OR d.status NOT IN ('en_produccion','active'));
END;
GO

-- [281] quality.tr_amfe_documents_audit ON quality.amfe_documents
GO
-- [873] quality.tr_amfe_documents_audit (TRIGGER)
ALTER TRIGGER [quality].[tr_amfe_documents_audit] ON [quality].[amfe_documents]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'amfe_documents', @id, @op, SYSTEM_USER, N'quality')
        END
GO

-- [282] quality.tr_amfe_lines_audit ON quality.amfe_lines
GO
-- [874] quality.tr_amfe_lines_audit (TRIGGER)
ALTER TRIGGER [quality].[tr_amfe_lines_audit] ON [quality].[amfe_lines]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'amfe_lines', @id, @op, SYSTEM_USER, N'quality')
        END
GO

-- [283] quality.tr_aql_inspections_audit ON quality.aql_inspections
GO
-- [875] quality.tr_aql_inspections_audit (TRIGGER)
ALTER TRIGGER [quality].[tr_aql_inspections_audit] ON [quality].[aql_inspections]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'aql_inspections', @id, @op, SYSTEM_USER, N'quality')
        END
GO

-- [284] quality.tr_capability_studies_audit ON quality.capability_studies
GO
ALTER TRIGGER [quality].[tr_capability_studies_audit] ON [quality].[capability_studies] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = 'UPDATE';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = 'INSERT';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = 'DELETE';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT 'capability_studies', @op, SYSTEM_USER, 'quality';
END
GO

-- [285] quality.tr_certificates_audit ON quality.certificates
GO
-- [876] quality.tr_certificates_audit (TRIGGER)
ALTER TRIGGER [quality].[tr_certificates_audit] ON [quality].[certificates]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'certificates', @id, @op, SYSTEM_USER, N'quality')
        END
GO

-- [286] quality.tr_cmm_feature_mapping_audit ON quality.cmm_feature_mapping
GO
-- [877] quality.tr_cmm_feature_mapping_audit (TRIGGER)
ALTER TRIGGER [quality].[tr_cmm_feature_mapping_audit] ON [quality].[cmm_feature_mapping]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'cmm_feature_mapping', @id, @op, SYSTEM_USER, N'quality')
        END
GO

-- [287] quality.tr_containment_actions_audit ON quality.containment_actions
GO
-- [878] quality.tr_containment_actions_audit (TRIGGER)
ALTER TRIGGER [quality].[tr_containment_actions_audit] ON [quality].[containment_actions]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'containment_actions', @id, @op, SYSTEM_USER, N'quality')
        END
GO

-- [288] quality.tr_control_measurements_audit ON quality.control_measurements
GO
ALTER TRIGGER [quality].[tr_control_measurements_audit] ON [quality].[control_measurements] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = 'UPDATE';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = 'INSERT';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = 'DELETE';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT 'control_measurements', @op, SYSTEM_USER, 'quality';
END
GO

-- [289] quality.tr_control_plan_characteristics_audit ON quality.control_plan_characteristics
GO
-- [879] quality.tr_control_plan_characteristics_audit (TRIGGER)
ALTER TRIGGER [quality].[tr_control_plan_characteristics_audit] ON [quality].[control_plan_characteristics]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'control_plan_characteristics', @id, @op, SYSTEM_USER, N'quality')
        END
GO

-- [290] quality.tr_control_plan_headers_audit ON quality.control_plan_headers
GO
ALTER TRIGGER [quality].[tr_control_plan_headers_audit] ON [quality].[control_plan_headers] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = 'UPDATE';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = 'INSERT';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = 'DELETE';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT 'control_plan_headers', @op, SYSTEM_USER, 'quality';
END
GO

-- [291] quality.tr_control_plan_items_audit ON quality.control_plan_items
GO
ALTER TRIGGER [quality].[tr_control_plan_items_audit] ON [quality].[control_plan_items] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = 'UPDATE';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = 'INSERT';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = 'DELETE';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT 'control_plan_items', @op, SYSTEM_USER, 'quality';
END
GO

-- [292] quality.tr_control_plans_audit ON quality.control_plans
GO
-- [880] quality.tr_control_plans_audit (TRIGGER)
ALTER TRIGGER [quality].[tr_control_plans_audit] ON [quality].[control_plans]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'control_plans', @id, @op, SYSTEM_USER, N'quality')
        END
GO

-- [293] quality.tr_corrective_actions_audit ON quality.corrective_actions
GO
-- [881] quality.tr_corrective_actions_audit (TRIGGER)
ALTER TRIGGER [quality].[tr_corrective_actions_audit] ON [quality].[corrective_actions]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = (SELECT TOP 1 capa_id FROM inserted UNION ALL SELECT TOP 1 capa_id FROM deleted)
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'corrective_actions', ISNULL(@id, 0), @op, SYSTEM_USER, N'quality')
        END
GO

-- [294] quality.tr_critical_characteristics_audit ON quality.critical_characteristics
GO
-- [882] quality.tr_critical_characteristics_audit (TRIGGER)
ALTER TRIGGER [quality].[tr_critical_characteristics_audit] ON [quality].[critical_characteristics]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'critical_characteristics', @id, @op, SYSTEM_USER, N'quality')
        END
GO

-- [295] quality.tr_customer_claims_audit ON quality.customer_claims
GO
-- [883] quality.tr_customer_claims_audit (TRIGGER)
ALTER TRIGGER [quality].[tr_customer_claims_audit] ON [quality].[customer_claims]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'customer_claims', @id, @op, SYSTEM_USER, N'quality')
        END
GO

-- [296] quality.tr_customer_satisfaction_audit ON quality.customer_satisfaction
GO
-- [884] quality.tr_customer_satisfaction_audit (TRIGGER)
ALTER TRIGGER [quality].[tr_customer_satisfaction_audit] ON [quality].[customer_satisfaction]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'customer_satisfaction', @id, @op, SYSTEM_USER, N'quality')
        END
GO

-- [297] quality.tr_customer_specific_requirements_audit ON quality.customer_specific_requirements
GO
ALTER TRIGGER [quality].[tr_customer_specific_requirements_audit] ON [quality].[customer_specific_requirements] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = 'UPDATE';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = 'INSERT';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = 'DELETE';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT 'customer_specific_requirements', @op, SYSTEM_USER, 'quality';
END
GO

-- [298] quality.tr_die_quality_incidents_audit ON quality.die_quality_incidents
GO
ALTER TRIGGER [quality].[tr_die_quality_incidents_audit] ON [quality].[die_quality_incidents] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = 'UPDATE';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = 'INSERT';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = 'DELETE';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT 'die_quality_incidents', @op, SYSTEM_USER, 'quality';
END
GO

-- [299] quality.tr_dimensional_measurements_audit ON quality.dimensional_measurements
GO
-- [885] quality.tr_dimensional_measurements_audit (TRIGGER)
ALTER TRIGGER [quality].[tr_dimensional_measurements_audit] ON [quality].[dimensional_measurements]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'dimensional_measurements', @id, @op, SYSTEM_USER, N'quality')
        END
GO

-- [300] quality.tr_dimensional_reports_audit ON quality.dimensional_reports
GO
ALTER TRIGGER [quality].[tr_dimensional_reports_audit] ON [quality].[dimensional_reports] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = 'UPDATE';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = 'INSERT';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = 'DELETE';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT 'dimensional_reports', @op, SYSTEM_USER, 'quality';
END
GO

-- [301] quality.tr_document_chain_audit ON quality.document_chain
GO
-- [886] quality.tr_document_chain_audit (TRIGGER)
ALTER TRIGGER [quality].[tr_document_chain_audit] ON [quality].[document_chain]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'document_chain', @id, @op, SYSTEM_USER, N'quality')
        END
GO

-- [302] quality.tr_document_type_definitions_audit ON quality.document_type_definitions
GO
ALTER TRIGGER [quality].[tr_document_type_definitions_audit] ON [quality].[document_type_definitions] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = 'UPDATE';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = 'INSERT';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = 'DELETE';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT 'document_type_definitions', @op, SYSTEM_USER, 'quality';
END
GO

-- [303] quality.tr_eight_d_workflow_audit ON quality.eight_d_workflow
GO
-- [887] quality.tr_eight_d_workflow_audit (TRIGGER)
ALTER TRIGGER [quality].[tr_eight_d_workflow_audit] ON [quality].[eight_d_workflow]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'eight_d_workflow', @id, @op, SYSTEM_USER, N'quality')
        END
GO

-- [304] quality.tr_fmea_headers_audit ON quality.fmea_headers
GO
ALTER TRIGGER [quality].[tr_fmea_headers_audit] ON [quality].[fmea_headers] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = 'UPDATE';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = 'INSERT';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = 'DELETE';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT 'fmea_headers', @op, SYSTEM_USER, 'quality';
END
GO

-- [305] quality.tr_fmea_items_audit ON quality.fmea_items
GO
ALTER TRIGGER [quality].[tr_fmea_items_audit] ON [quality].[fmea_items] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = 'UPDATE';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = 'INSERT';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = 'DELETE';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT 'fmea_items', @op, SYSTEM_USER, 'quality';
END
GO

-- [306] quality.tr_gate_definitions_audit ON quality.gate_definitions
GO
-- [888] quality.tr_gate_definitions_audit (TRIGGER)
ALTER TRIGGER [quality].[tr_gate_definitions_audit] ON [quality].[gate_definitions]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = (SELECT TOP 1 id FROM inserted UNION ALL SELECT TOP 1 id FROM deleted)
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'gate_definitions', ISNULL(@id, 0), @op, SYSTEM_USER, N'quality')
        END
GO

-- [307] quality.tr_homologation_checklists_audit ON quality.homologation_checklists
GO
-- [889] quality.tr_homologation_checklists_audit (TRIGGER)
ALTER TRIGGER [quality].[tr_homologation_checklists_audit] ON [quality].[homologation_checklists]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'homologation_checklists', @id, @op, SYSTEM_USER, N'quality')
        END
GO

-- [308] quality.tr_homologation_items_audit ON quality.homologation_items
GO
-- [890] quality.tr_homologation_items_audit (TRIGGER)
ALTER TRIGGER [quality].[tr_homologation_items_audit] ON [quality].[homologation_items]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'homologation_items', @id, @op, SYSTEM_USER, N'quality')
        END
GO

-- [309] quality.tr_homologation_template_items_audit ON quality.homologation_template_items
GO
-- [891] quality.tr_homologation_template_items_audit (TRIGGER)
ALTER TRIGGER [quality].[tr_homologation_template_items_audit] ON [quality].[homologation_template_items]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'homologation_template_items', @id, @op, SYSTEM_USER, N'quality')
        END
GO

-- [310] quality.tr_incoming_inspections_audit ON quality.incoming_inspections
GO
ALTER TRIGGER [quality].[tr_incoming_inspections_audit] ON [quality].[incoming_inspections] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = 'UPDATE';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = 'INSERT';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = 'DELETE';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT 'incoming_inspections', @op, SYSTEM_USER, 'quality';
END
GO

-- [311] quality.tr_incoming_parameters_audit ON quality.incoming_parameters
GO
-- [892] quality.tr_incoming_parameters_audit (TRIGGER)
ALTER TRIGGER [quality].[tr_incoming_parameters_audit] ON [quality].[incoming_parameters]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'incoming_parameters', @id, @op, SYSTEM_USER, N'quality')
        END
GO

-- [312] quality.tr_lab_accreditations_audit ON quality.lab_accreditations
GO
-- [893] quality.tr_lab_accreditations_audit (TRIGGER)
ALTER TRIGGER [quality].[tr_lab_accreditations_audit] ON [quality].[lab_accreditations]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'lab_accreditations', @id, @op, SYSTEM_USER, N'quality')
        END
GO

-- [313] quality.tr_lab_test_methods_audit ON quality.lab_test_methods
GO
-- [894] quality.tr_lab_test_methods_audit (TRIGGER)
ALTER TRIGGER [quality].[tr_lab_test_methods_audit] ON [quality].[lab_test_methods]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'lab_test_methods', @id, @op, SYSTEM_USER, N'quality')
        END
GO

-- [314] quality.tr_lot_certificates_audit ON quality.lot_certificates
GO
ALTER TRIGGER [quality].[tr_lot_certificates_audit] ON [quality].[lot_certificates] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = 'UPDATE';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = 'INSERT';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = 'DELETE';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT 'lot_certificates', @op, SYSTEM_USER, 'quality';
END
GO

-- [315] quality.tr_msa_studies_audit ON quality.msa_studies
GO
-- [895] quality.tr_msa_studies_audit (TRIGGER)
ALTER TRIGGER [quality].[tr_msa_studies_audit] ON [quality].[msa_studies]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'msa_studies', @id, @op, SYSTEM_USER, N'quality')
        END
GO

-- [316] quality.tr_non_conformances_audit ON quality.non_conformances
GO
-- [896] quality.tr_non_conformances_audit (TRIGGER)
ALTER TRIGGER [quality].[tr_non_conformances_audit] ON [quality].[non_conformances]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'non_conformances', @id, @op, SYSTEM_USER, N'quality')
        END
GO

-- [317] quality.tr_non_conformities_audit ON quality.non_conformities
GO
-- [897] quality.tr_non_conformities_audit (TRIGGER)
ALTER TRIGGER [quality].[tr_non_conformities_audit] ON [quality].[non_conformities]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'non_conformities', @id, @op, SYSTEM_USER, N'quality')
        END
GO

-- [318] quality.tr_ppap_elements_audit ON quality.ppap_elements
GO
-- [898] quality.tr_ppap_elements_audit (TRIGGER)
ALTER TRIGGER [quality].[tr_ppap_elements_audit] ON [quality].[ppap_elements]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'ppap_elements', @id, @op, SYSTEM_USER, N'quality')
        END
GO

-- [319] quality.tr_ppap_spc_evidence_audit ON quality.ppap_spc_evidence
GO
-- [899] quality.tr_ppap_spc_evidence_audit (TRIGGER)
ALTER TRIGGER [quality].[tr_ppap_spc_evidence_audit] ON [quality].[ppap_spc_evidence]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'ppap_spc_evidence', @id, @op, SYSTEM_USER, N'quality')
        END
GO

-- [320] quality.tr_ppap_submissions_audit ON quality.ppap_submissions
GO
-- [900] quality.tr_ppap_submissions_audit (TRIGGER)
ALTER TRIGGER [quality].[tr_ppap_submissions_audit] ON [quality].[ppap_submissions]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'ppap_submissions', @id, @op, SYSTEM_USER, N'quality')
        END
GO

-- [321] quality.tr_problem_reports_8d_audit ON quality.problem_reports_8d
GO
-- [901] quality.tr_problem_reports_8d_audit (TRIGGER)
ALTER TRIGGER [quality].[tr_problem_reports_8d_audit] ON [quality].[problem_reports_8d]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = (SELECT TOP 1 report_id FROM inserted UNION ALL SELECT TOP 1 report_id FROM deleted)
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'problem_reports_8d', ISNULL(@id, 0), @op, SYSTEM_USER, N'quality')
        END
GO

-- [322] quality.tr_production_registers_audit ON quality.production_registers
GO
ALTER TRIGGER [quality].[tr_production_registers_audit] ON [quality].[production_registers] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = 'UPDATE';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = 'INSERT';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = 'DELETE';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT 'production_registers', @op, SYSTEM_USER, 'quality';
END
GO

-- [323] quality.tr_quality_gates_audit ON quality.quality_gates
GO
-- [902] quality.tr_quality_gates_audit (TRIGGER)
ALTER TRIGGER [quality].[tr_quality_gates_audit] ON [quality].[quality_gates]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'quality_gates', @id, @op, SYSTEM_USER, N'quality')
        END
GO

-- [324] quality.tr_spc_capability_audit ON quality.spc_capability
GO
-- [903] quality.tr_spc_capability_audit (TRIGGER)
ALTER TRIGGER [quality].[tr_spc_capability_audit] ON [quality].[spc_capability]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = (SELECT TOP 1 capability_id FROM inserted UNION ALL SELECT TOP 1 capability_id FROM deleted)
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'spc_capability', ISNULL(@id, 0), @op, SYSTEM_USER, N'quality')
        END
GO

-- [325] quality.tr_spc_charts_audit ON quality.spc_charts
GO
-- [904] quality.tr_spc_charts_audit (TRIGGER)
ALTER TRIGGER [quality].[tr_spc_charts_audit] ON [quality].[spc_charts]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = (SELECT TOP 1 chart_id FROM inserted UNION ALL SELECT TOP 1 chart_id FROM deleted)
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'spc_charts', ISNULL(@id, 0), @op, SYSTEM_USER, N'quality')
        END
GO

-- [326] quality.tr_spc_measurements_audit ON quality.spc_measurements
GO
-- [905] quality.tr_spc_measurements_audit (TRIGGER)
ALTER TRIGGER [quality].[tr_spc_measurements_audit] ON [quality].[spc_measurements]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'spc_measurements', @id, @op, SYSTEM_USER, N'quality')
        END
GO

-- [327] quality.tr_spc_readings_audit ON quality.spc_readings
GO
-- [906] quality.tr_spc_readings_audit (TRIGGER)
ALTER TRIGGER [quality].[tr_spc_readings_audit] ON [quality].[spc_readings]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = (SELECT TOP 1 reading_id FROM inserted UNION ALL SELECT TOP 1 reading_id FROM deleted)
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'spc_readings', ISNULL(@id, 0), @op, SYSTEM_USER, N'quality')
        END
GO

-- [328] quality.tr_vda_process_elements_audit ON quality.vda_process_elements
GO
ALTER TRIGGER [quality].[tr_vda_process_elements_audit] ON [quality].[vda_process_elements] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = 'UPDATE';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = 'INSERT';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = 'DELETE';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT 'vda_process_elements', @op, SYSTEM_USER, 'quality';
END
GO

-- [329] quality.tr_vda65_audit_items_audit ON quality.vda65_audit_items
GO
-- [907] quality.tr_vda65_audit_items_audit (TRIGGER)
ALTER TRIGGER [quality].[tr_vda65_audit_items_audit] ON [quality].[vda65_audit_items]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'vda65_audit_items', @id, @op, SYSTEM_USER, N'quality')
        END
GO

-- [330] quality.tr_vda65_product_audits_audit ON quality.vda65_product_audits
GO
ALTER TRIGGER [quality].[tr_vda65_product_audits_audit] ON [quality].[vda65_product_audits] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = 'UPDATE';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = 'INSERT';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = 'DELETE';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT 'vda65_product_audits', @op, SYSTEM_USER, 'quality';
END
GO

-- [331] quality.tr_vision_inspections_audit ON quality.vision_inspections
GO
-- [908] quality.tr_vision_inspections_audit (TRIGGER)
ALTER TRIGGER [quality].[tr_vision_inspections_audit] ON [quality].[vision_inspections]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'vision_inspections', @id, @op, SYSTEM_USER, N'quality')
        END
GO

-- [332] quality.tr_vision_measurement_points_audit ON quality.vision_measurement_points
GO
-- [909] quality.tr_vision_measurement_points_audit (TRIGGER)
ALTER TRIGGER [quality].[tr_vision_measurement_points_audit] ON [quality].[vision_measurement_points]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'vision_measurement_points', @id, @op, SYSTEM_USER, N'quality')
        END
GO

-- [333] quality.tr_vision_stations_audit ON quality.vision_stations
GO
-- [910] quality.tr_vision_stations_audit (TRIGGER)
ALTER TRIGGER [quality].[tr_vision_stations_audit] ON [quality].[vision_stations]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'vision_stations', @id, @op, SYSTEM_USER, N'quality')
        END
GO

-- [334] rdi.tr_collaborations_audit ON rdi.collaborations
GO
-- [964] rdi.tr_collaborations_audit (TRIGGER)
ALTER TRIGGER [rdi].[tr_collaborations_audit] ON [rdi].[collaborations]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('collaborations', 'rdi', @operation, CURRENT_USER)
    END
GO

-- [335] rdi.tr_experiments_audit ON rdi.experiments
GO
-- [965] rdi.tr_experiments_audit (TRIGGER)
ALTER TRIGGER [rdi].[tr_experiments_audit] ON [rdi].[experiments]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('experiments', 'rdi', @operation, CURRENT_USER)
    END
GO

-- [336] rdi.tr_innovation_initiatives_audit ON rdi.innovation_initiatives
GO
-- [966] rdi.tr_innovation_initiatives_audit (TRIGGER)
ALTER TRIGGER [rdi].[tr_innovation_initiatives_audit] ON [rdi].[innovation_initiatives]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('innovation_initiatives', 'rdi', @operation, CURRENT_USER)
    END
GO

-- [337] rdi.tr_intellectual_property_audit ON rdi.intellectual_property
GO
-- [967] rdi.tr_intellectual_property_audit (TRIGGER)
ALTER TRIGGER [rdi].[tr_intellectual_property_audit] ON [rdi].[intellectual_property]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('intellectual_property', 'rdi', @operation, CURRENT_USER)
    END
GO

-- [338] rdi.tr_knowledge_assets_audit ON rdi.knowledge_assets
GO
-- [968] rdi.tr_knowledge_assets_audit (TRIGGER)
ALTER TRIGGER [rdi].[tr_knowledge_assets_audit] ON [rdi].[knowledge_assets]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('knowledge_assets', 'rdi', @operation, CURRENT_USER)
    END
GO

-- [339] rdi.tr_lessons_learned_audit ON rdi.lessons_learned
GO
-- [969] rdi.tr_lessons_learned_audit (TRIGGER)
ALTER TRIGGER [rdi].[tr_lessons_learned_audit] ON [rdi].[lessons_learned]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('lessons_learned', 'rdi', @operation, CURRENT_USER)
    END
GO

-- [340] rdi.tr_material_trials_audit ON rdi.material_trials
GO
-- [970] rdi.tr_material_trials_audit (TRIGGER)
ALTER TRIGGER [rdi].[tr_material_trials_audit] ON [rdi].[material_trials]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('material_trials', 'rdi', @operation, CURRENT_USER)
    END
GO

-- [341] rdi.tr_project_budget_audit ON rdi.project_budget
GO
-- [971] rdi.tr_project_budget_audit (TRIGGER)
ALTER TRIGGER [rdi].[tr_project_budget_audit] ON [rdi].[project_budget]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('project_budget', 'rdi', @operation, CURRENT_USER)
    END
GO

-- [342] rdi.tr_project_team_audit ON rdi.project_team
GO
-- [972] rdi.tr_project_team_audit (TRIGGER)
ALTER TRIGGER [rdi].[tr_project_team_audit] ON [rdi].[project_team]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('project_team', 'rdi', @operation, CURRENT_USER)
    END
GO

-- [343] rdi.tr_research_projects_audit ON rdi.research_projects
GO
-- [973] rdi.tr_research_projects_audit (TRIGGER)
ALTER TRIGGER [rdi].[tr_research_projects_audit] ON [rdi].[research_projects]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('research_projects', 'rdi', @operation, CURRENT_USER)
    END
GO

-- [344] rdi.tr_stamping_trials_audit ON rdi.stamping_trials
GO
-- [974] rdi.tr_stamping_trials_audit (TRIGGER)
ALTER TRIGGER [rdi].[tr_stamping_trials_audit] ON [rdi].[stamping_trials]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('stamping_trials', 'rdi', @operation, CURRENT_USER)
    END
GO

-- [345] rdi.tr_technology_watch_audit ON rdi.technology_watch
GO
-- [975] rdi.tr_technology_watch_audit (TRIGGER)
ALTER TRIGGER [rdi].[tr_technology_watch_audit] ON [rdi].[technology_watch]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('technology_watch', 'rdi', @operation, CURRENT_USER)
    END
GO

-- [346] rrhh.tr_calendar_days_audit ON rrhh.calendar_days
GO
-- [988] rrhh.tr_calendar_days_audit (TRIGGER)
ALTER TRIGGER [rrhh].[tr_calendar_days_audit] ON [rrhh].[calendar_days]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'calendar_days', @id, @op, SYSTEM_USER, N'rrhh')
        END
GO

-- [347] rrhh.tr_chr_events_audit ON rrhh.chr_events
GO
-- [989] rrhh.tr_chr_events_audit (TRIGGER)
ALTER TRIGGER [rrhh].[tr_chr_events_audit] ON [rrhh].[chr_events]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'chr_events', @id, @op, SYSTEM_USER, N'rrhh')
        END
GO

-- [348] rrhh.tr_chr_snapshots_audit ON rrhh.chr_snapshots
GO
-- [990] rrhh.tr_chr_snapshots_audit (TRIGGER)
ALTER TRIGGER [rrhh].[tr_chr_snapshots_audit] ON [rrhh].[chr_snapshots]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'chr_snapshots', @id, @op, SYSTEM_USER, N'rrhh')
        END
GO

-- [349] rrhh.tr_empleados_audit ON rrhh.empleados
GO
-- [991] rrhh.tr_empleados_audit (TRIGGER)
ALTER TRIGGER [rrhh].[tr_empleados_audit] ON [rrhh].[empleados]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = (SELECT TOP 1 id FROM inserted UNION ALL SELECT TOP 1 id FROM deleted)
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'empleados', ISNULL(@id, 0), @op, SYSTEM_USER, N'rrhh')
        END
GO

-- [350] rrhh.tr_employee_absences_audit ON rrhh.employee_absences
GO
-- [992] rrhh.tr_employee_absences_audit (TRIGGER)
ALTER TRIGGER [rrhh].[tr_employee_absences_audit] ON [rrhh].[employee_absences]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'employee_absences', @id, @op, SYSTEM_USER, N'rrhh')
        END
GO

-- [351] rrhh.tr_epi_assignments_audit ON rrhh.epi_assignments
GO
ALTER TRIGGER [rrhh].[tr_epi_assignments_audit] ON [rrhh].[epi_assignments] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = 'UPDATE';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = 'INSERT';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = 'DELETE';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT 'epi_assignments', @op, SYSTEM_USER, 'rrhh';
END
GO

-- [352] rrhh.tr_epi_types_audit ON rrhh.epi_types
GO
ALTER TRIGGER [rrhh].[tr_epi_types_audit] ON [rrhh].[epi_types] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = 'UPDATE';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = 'INSERT';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = 'DELETE';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT 'epi_types', @op, SYSTEM_USER, 'rrhh';
END
GO

-- [353] rrhh.tr_fatigue_records_audit ON rrhh.fatigue_records
GO
ALTER TRIGGER [rrhh].[tr_fatigue_records_audit] ON [rrhh].[fatigue_records] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = 'UPDATE';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = 'INSERT';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = 'DELETE';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT 'fatigue_records', @op, SYSTEM_USER, 'rrhh';
END
GO

-- [354] rrhh.tr_gct_costes_directos_audit ON rrhh.gct_costes_directos
GO
-- [993] rrhh.tr_gct_costes_directos_audit (TRIGGER)
ALTER TRIGGER [rrhh].[tr_gct_costes_directos_audit] ON [rrhh].[gct_costes_directos]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = (SELECT TOP 1 id FROM inserted UNION ALL SELECT TOP 1 id FROM deleted)
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'gct_costes_directos', ISNULL(@id, 0), @op, SYSTEM_USER, N'rrhh')
        END
GO

-- [355] rrhh.tr_gct_gastos_indirectos_audit ON rrhh.gct_gastos_indirectos
GO
-- [994] rrhh.tr_gct_gastos_indirectos_audit (TRIGGER)
ALTER TRIGGER [rrhh].[tr_gct_gastos_indirectos_audit] ON [rrhh].[gct_gastos_indirectos]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = (SELECT TOP 1 id FROM inserted UNION ALL SELECT TOP 1 id FROM deleted)
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'gct_gastos_indirectos', ISNULL(@id, 0), @op, SYSTEM_USER, N'rrhh')
        END
GO

-- [356] rrhh.tr_gct_parametros_audit ON rrhh.gct_parametros
GO
-- [995] rrhh.tr_gct_parametros_audit (TRIGGER)
ALTER TRIGGER [rrhh].[tr_gct_parametros_audit] ON [rrhh].[gct_parametros]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = (SELECT TOP 1 id FROM inserted UNION ALL SELECT TOP 1 id FROM deleted)
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'gct_parametros', ISNULL(@id, 0), @op, SYSTEM_USER, N'rrhh')
        END
GO

-- [357] rrhh.tr_gct_personal_audit ON rrhh.gct_personal
GO
-- [996] rrhh.tr_gct_personal_audit (TRIGGER)
ALTER TRIGGER [rrhh].[tr_gct_personal_audit] ON [rrhh].[gct_personal]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'gct_personal', @id, @op, SYSTEM_USER, N'rrhh')
        END
GO

-- [358] rrhh.tr_iluo_matrix_audit ON rrhh.iluo_matrix
GO
-- [997] rrhh.tr_iluo_matrix_audit (TRIGGER)
ALTER TRIGGER [rrhh].[tr_iluo_matrix_audit] ON [rrhh].[iluo_matrix]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'iluo_matrix', @id, @op, SYSTEM_USER, N'rrhh')
        END
GO

-- [359] rrhh.tr_iluo_qualifications_audit ON rrhh.iluo_qualifications
GO
-- [998] rrhh.tr_iluo_qualifications_audit (TRIGGER)
ALTER TRIGGER [rrhh].[tr_iluo_qualifications_audit] ON [rrhh].[iluo_qualifications]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'iluo_qualifications', @id, @op, SYSTEM_USER, N'rrhh')
        END
GO

-- [360] rrhh.tr_knowledge_transfer_requirements_audit ON rrhh.knowledge_transfer_requirements
GO
-- [999] rrhh.tr_knowledge_transfer_requirements_audit (TRIGGER)
ALTER TRIGGER [rrhh].[tr_knowledge_transfer_requirements_audit] ON [rrhh].[knowledge_transfer_requirements]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'knowledge_transfer_requirements', @id, @op, SYSTEM_USER, N'rrhh')
        END
GO

-- [361] rrhh.tr_knowledge_transfer_sessions_audit ON rrhh.knowledge_transfer_sessions
GO
-- [1000] rrhh.tr_knowledge_transfer_sessions_audit (TRIGGER)
ALTER TRIGGER [rrhh].[tr_knowledge_transfer_sessions_audit] ON [rrhh].[knowledge_transfer_sessions]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'knowledge_transfer_sessions', @id, @op, SYSTEM_USER, N'rrhh')
        END
GO

-- [362] rrhh.tr_machine_iluo_requirements_audit ON rrhh.machine_iluo_requirements
GO
ALTER TRIGGER [rrhh].[tr_machine_iluo_requirements_audit] ON [rrhh].[machine_iluo_requirements] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = 'UPDATE';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = 'INSERT';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = 'DELETE';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT 'machine_iluo_requirements', @op, SYSTEM_USER, 'rrhh';
END
GO

-- [363] rrhh.tr_onboarding_kits_audit ON rrhh.onboarding_kits
GO
-- [1001] rrhh.tr_onboarding_kits_audit (TRIGGER)
ALTER TRIGGER [rrhh].[tr_onboarding_kits_audit] ON [rrhh].[onboarding_kits]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'onboarding_kits', @id, @op, SYSTEM_USER, N'rrhh')
        END
GO

-- [364] rrhh.tr_onboarding_tasks_audit ON rrhh.onboarding_tasks
GO
ALTER TRIGGER [rrhh].[tr_onboarding_tasks_audit] ON [rrhh].[onboarding_tasks] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = 'UPDATE';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = 'INSERT';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = 'DELETE';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT 'onboarding_tasks', @op, SYSTEM_USER, 'rrhh';
END
GO

-- [365] rrhh.tr_pgo_achievements_audit ON rrhh.pgo_achievements
GO
-- [1002] rrhh.tr_pgo_achievements_audit (TRIGGER)
ALTER TRIGGER [rrhh].[tr_pgo_achievements_audit] ON [rrhh].[pgo_achievements]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'pgo_achievements', @id, @op, SYSTEM_USER, N'rrhh')
        END
GO

-- [366] rrhh.tr_pgo_evaluations_audit ON rrhh.pgo_evaluations
GO
ALTER TRIGGER [rrhh].[tr_pgo_evaluations_audit] ON [rrhh].[pgo_evaluations] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = 'UPDATE';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = 'INSERT';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = 'DELETE';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT 'pgo_evaluations', @op, SYSTEM_USER, 'rrhh';
END
GO

-- [367] rrhh.tr_pgo_improvement_proposals_audit ON rrhh.pgo_improvement_proposals
GO
-- [1003] rrhh.tr_pgo_improvement_proposals_audit (TRIGGER)
ALTER TRIGGER [rrhh].[tr_pgo_improvement_proposals_audit] ON [rrhh].[pgo_improvement_proposals]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'pgo_improvement_proposals', @id, @op, SYSTEM_USER, N'rrhh')
        END
GO

-- [368] rrhh.tr_pgo_knowledge_shares_audit ON rrhh.pgo_knowledge_shares
GO
-- [1004] rrhh.tr_pgo_knowledge_shares_audit (TRIGGER)
ALTER TRIGGER [rrhh].[tr_pgo_knowledge_shares_audit] ON [rrhh].[pgo_knowledge_shares]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'pgo_knowledge_shares', @id, @op, SYSTEM_USER, N'rrhh')
        END
GO

-- [369] rrhh.tr_pgo_recognitions_audit ON rrhh.pgo_recognitions
GO
-- [1005] rrhh.tr_pgo_recognitions_audit (TRIGGER)
ALTER TRIGGER [rrhh].[tr_pgo_recognitions_audit] ON [rrhh].[pgo_recognitions]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'pgo_recognitions', @id, @op, SYSTEM_USER, N'rrhh')
        END
GO

-- [370] rrhh.tr_proposal_collaborators_audit ON rrhh.proposal_collaborators
GO
-- [1006] rrhh.tr_proposal_collaborators_audit (TRIGGER)
ALTER TRIGGER [rrhh].[tr_proposal_collaborators_audit] ON [rrhh].[proposal_collaborators]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'proposal_collaborators', @id, @op, SYSTEM_USER, N'rrhh')
        END
GO

-- [371] rrhh.tr_proposal_impact_assessments_audit ON rrhh.proposal_impact_assessments
GO
ALTER TRIGGER [rrhh].[tr_proposal_impact_assessments_audit] ON [rrhh].[proposal_impact_assessments] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = 'UPDATE';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = 'INSERT';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = 'DELETE';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT 'proposal_impact_assessments', @op, SYSTEM_USER, 'rrhh';
END
GO

-- [372] rrhh.tr_puestos_audit ON rrhh.puestos
GO
ALTER TRIGGER [rrhh].[tr_puestos_audit] ON [rrhh].[puestos] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = 'UPDATE';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = 'INSERT';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = 'DELETE';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT 'puestos', @op, SYSTEM_USER, 'rrhh';
END
GO

-- [373] rrhh.tr_reputation_badges_audit ON rrhh.reputation_badges
GO
-- [1007] rrhh.tr_reputation_badges_audit (TRIGGER)
ALTER TRIGGER [rrhh].[tr_reputation_badges_audit] ON [rrhh].[reputation_badges]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'reputation_badges', @id, @op, SYSTEM_USER, N'rrhh')
        END
GO

-- [374] rrhh.tr_risk_assessments_audit ON rrhh.risk_assessments
GO
ALTER TRIGGER [rrhh].[tr_risk_assessments_audit] ON [rrhh].[risk_assessments] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = 'UPDATE';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = 'INSERT';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = 'DELETE';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT 'risk_assessments', @op, SYSTEM_USER, 'rrhh';
END
GO

-- [375] rrhh.tr_safety_training_attendees_audit ON rrhh.safety_training_attendees
GO
-- [1008] rrhh.tr_safety_training_attendees_audit (TRIGGER)
ALTER TRIGGER [rrhh].[tr_safety_training_attendees_audit] ON [rrhh].[safety_training_attendees]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'safety_training_attendees', @id, @op, SYSTEM_USER, N'rrhh')
        END
GO

-- [376] rrhh.tr_safety_trainings_audit ON rrhh.safety_trainings
GO
ALTER TRIGGER [rrhh].[tr_safety_trainings_audit] ON [rrhh].[safety_trainings] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = 'UPDATE';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = 'INSERT';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = 'DELETE';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT 'safety_trainings', @op, SYSTEM_USER, 'rrhh';
END
GO

-- [377] rrhh.tr_salary_groups_audit ON rrhh.salary_groups
GO
-- [1009] rrhh.tr_salary_groups_audit (TRIGGER)
ALTER TRIGGER [rrhh].[tr_salary_groups_audit] ON [rrhh].[salary_groups]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'salary_groups', @id, @op, SYSTEM_USER, N'rrhh')
        END
GO

-- [378] rrhh.tr_skill_categories_audit ON rrhh.skill_categories
GO
-- [1010] rrhh.tr_skill_categories_audit (TRIGGER)
ALTER TRIGGER [rrhh].[tr_skill_categories_audit] ON [rrhh].[skill_categories]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'skill_categories', @id, @op, SYSTEM_USER, N'rrhh')
        END
GO

-- [379] rrhh.tr_staff_badges_audit ON rrhh.staff_badges
GO
-- [1011] rrhh.tr_staff_badges_audit (TRIGGER)
ALTER TRIGGER [rrhh].[tr_staff_badges_audit] ON [rrhh].[staff_badges]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'staff_badges', @id, @op, SYSTEM_USER, N'rrhh')
        END
GO

-- [380] rrhh.tr_work_calendars_audit ON rrhh.work_calendars
GO
-- [1012] rrhh.tr_work_calendars_audit (TRIGGER)
ALTER TRIGGER [rrhh].[tr_work_calendars_audit] ON [rrhh].[work_calendars]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'work_calendars', @id, @op, SYSTEM_USER, N'rrhh')
        END
GO

-- [381] rrhh.tr_workplace_incidents_audit ON rrhh.workplace_incidents
GO
-- [1013] rrhh.tr_workplace_incidents_audit (TRIGGER)
ALTER TRIGGER [rrhh].[tr_workplace_incidents_audit] ON [rrhh].[workplace_incidents]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
    IF @op IS NULL RETURN;  -- V412 guard defensivo

            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'workplace_incidents', @id, @op, SYSTEM_USER, N'rrhh')
        END
GO

-- [382] safety.tr_epi_catalog_audit ON safety.epi_catalog
GO
-- [1050] safety.tr_epi_catalog_audit (TRIGGER)
ALTER TRIGGER [safety].[tr_epi_catalog_audit] ON [safety].[epi_catalog]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('epi_catalog', 'safety', @operation, CURRENT_USER)
    END
GO

-- [383] safety.tr_epi_deliveries_audit ON safety.epi_deliveries
GO
-- [1051] safety.tr_epi_deliveries_audit (TRIGGER)
ALTER TRIGGER [safety].[tr_epi_deliveries_audit] ON [safety].[epi_deliveries]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('epi_deliveries', 'safety', @operation, CURRENT_USER)
    END
GO

-- [384] security.tr_audit_trail_audit ON security.audit_trail
GO
-- [1054] security.tr_audit_trail_audit (TRIGGER)
ALTER TRIGGER [security].[tr_audit_trail_audit] ON [security].[audit_trail]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('audit_trail', 'security', @operation, CURRENT_USER)
    END
GO

-- [385] security.tr_user_companies_audit ON security.user_companies
GO
-- [1055] security.tr_user_companies_audit (TRIGGER)
ALTER TRIGGER [security].[tr_user_companies_audit] ON [security].[user_companies]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('user_companies', 'security', @operation, CURRENT_USER)
    END
GO

-- [386] supply.tr_coil_fractions_audit ON supply.coil_fractions
GO
-- [1058] supply.tr_coil_fractions_audit (TRIGGER)
ALTER TRIGGER [supply].[tr_coil_fractions_audit] ON [supply].[coil_fractions]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('coil_fractions', 'supply', @operation, CURRENT_USER)
    END
GO

-- [387] supply.tr_material_criticality_audit ON supply.material_criticality
GO
-- [1059] supply.tr_material_criticality_audit (TRIGGER)
ALTER TRIGGER [supply].[tr_material_criticality_audit] ON [supply].[material_criticality]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('material_criticality', 'supply', @operation, CURRENT_USER)
    END
GO

-- [388] supply.tr_supplier_materials_audit ON supply.supplier_materials
GO
-- [1060] supply.tr_supplier_materials_audit (TRIGGER)
ALTER TRIGGER [supply].[tr_supplier_materials_audit] ON [supply].[supplier_materials]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('supplier_materials', 'supply', @operation, CURRENT_USER)
    END
GO

-- [389] supply.tr_supplier_performance_audit ON supply.supplier_performance
GO
-- [1061] supply.tr_supplier_performance_audit (TRIGGER)
ALTER TRIGGER [supply].[tr_supplier_performance_audit] ON [supply].[supplier_performance]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('supplier_performance', 'supply', @operation, CURRENT_USER)
    END
GO

-- [390] supply.tr_supply_risk_events_audit ON supply.supply_risk_events
GO
-- [1062] supply.tr_supply_risk_events_audit (TRIGGER)
ALTER TRIGGER [supply].[tr_supply_risk_events_audit] ON [supply].[supply_risk_events]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('supply_risk_events', 'supply', @operation, CURRENT_USER)
    END
GO

-- [391] sustainability.tr_carbon_targets_audit ON sustainability.carbon_targets
GO
-- [1068] sustainability.tr_carbon_targets_audit (TRIGGER)
ALTER TRIGGER [sustainability].[tr_carbon_targets_audit] ON [sustainability].[carbon_targets]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('carbon_targets', 'sustainability', @operation, CURRENT_USER)
    END
GO

-- [392] sustainability.tr_consumption_records_audit ON sustainability.consumption_records
GO
-- [1069] sustainability.tr_consumption_records_audit (TRIGGER)
ALTER TRIGGER [sustainability].[tr_consumption_records_audit] ON [sustainability].[consumption_records]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('consumption_records', 'sustainability', @operation, CURRENT_USER)
    END
GO

-- [393] sustainability.tr_emission_factors_audit ON sustainability.emission_factors
GO
-- [1070] sustainability.tr_emission_factors_audit (TRIGGER)
ALTER TRIGGER [sustainability].[tr_emission_factors_audit] ON [sustainability].[emission_factors]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('emission_factors', 'sustainability', @operation, CURRENT_USER)
    END
GO

-- [394] sustainability.tr_energy_readings_audit ON sustainability.energy_readings
GO
-- [1071] sustainability.tr_energy_readings_audit (TRIGGER)
ALTER TRIGGER [sustainability].[tr_energy_readings_audit] ON [sustainability].[energy_readings]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('energy_readings', 'sustainability', @operation, CURRENT_USER)
    END
GO

-- [395] sustainability.tr_gri_disclosures_audit ON sustainability.gri_disclosures
GO
-- [1072] sustainability.tr_gri_disclosures_audit (TRIGGER)
ALTER TRIGGER [sustainability].[tr_gri_disclosures_audit] ON [sustainability].[gri_disclosures]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('gri_disclosures', 'sustainability', @operation, CURRENT_USER)
    END
GO

-- [396] sustainability.tr_gri_reports_audit ON sustainability.gri_reports
GO
-- [1073] sustainability.tr_gri_reports_audit (TRIGGER)
ALTER TRIGGER [sustainability].[tr_gri_reports_audit] ON [sustainability].[gri_reports]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('gri_reports', 'sustainability', @operation, CURRENT_USER)
    END
GO

-- [397] sustainability.tr_product_carbon_footprint_audit ON sustainability.product_carbon_footprint
GO
-- [1074] sustainability.tr_product_carbon_footprint_audit (TRIGGER)
ALTER TRIGGER [sustainability].[tr_product_carbon_footprint_audit] ON [sustainability].[product_carbon_footprint]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('product_carbon_footprint', 'sustainability', @operation, CURRENT_USER)
    END
GO

-- [398] sustainability.tr_supplier_esg_scores_audit ON sustainability.supplier_esg_scores
GO
-- [1075] sustainability.tr_supplier_esg_scores_audit (TRIGGER)
ALTER TRIGGER [sustainability].[tr_supplier_esg_scores_audit] ON [sustainability].[supplier_esg_scores]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('supplier_esg_scores', 'sustainability', @operation, CURRENT_USER)
    END
GO

-- [399] sustainability.tr_sustainability_targets_audit ON sustainability.sustainability_targets
GO
-- [1076] sustainability.tr_sustainability_targets_audit (TRIGGER)
ALTER TRIGGER [sustainability].[tr_sustainability_targets_audit] ON [sustainability].[sustainability_targets]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('sustainability_targets', 'sustainability', @operation, CURRENT_USER)
    END
GO

-- [400] sustainability.tr_waste_records_audit ON sustainability.waste_records
GO
-- [1077] sustainability.tr_waste_records_audit (TRIGGER)
ALTER TRIGGER [sustainability].[tr_waste_records_audit] ON [sustainability].[waste_records]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('waste_records', 'sustainability', @operation, CURRENT_USER)
    END
GO

-- [401] sustainability.tr_water_consumption_audit ON sustainability.water_consumption
GO
-- [1078] sustainability.tr_water_consumption_audit (TRIGGER)
ALTER TRIGGER [sustainability].[tr_water_consumption_audit] ON [sustainability].[water_consumption]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('water_consumption', 'sustainability', @operation, CURRENT_USER)
    END
GO

-- [402] telemetry.tr_aggregator_tokens_audit ON telemetry.aggregator_tokens
GO
-- [1090] telemetry.tr_aggregator_tokens_audit (TRIGGER)
ALTER TRIGGER [telemetry].[tr_aggregator_tokens_audit] ON [telemetry].[aggregator_tokens]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('aggregator_tokens', 'telemetry', @operation, CURRENT_USER)
    END
GO

-- [403] telemetry.tr_anomaly_rules_audit ON telemetry.anomaly_rules
GO
-- [1091] telemetry.tr_anomaly_rules_audit (TRIGGER)
ALTER TRIGGER [telemetry].[tr_anomaly_rules_audit] ON [telemetry].[anomaly_rules]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('anomaly_rules', 'telemetry', @operation, CURRENT_USER)
    END
GO

-- [404] telemetry.tr_csv_schema_definitions_audit ON telemetry.csv_schema_definitions
GO
-- [1092] telemetry.tr_csv_schema_definitions_audit (TRIGGER)
ALTER TRIGGER [telemetry].[tr_csv_schema_definitions_audit] ON [telemetry].[csv_schema_definitions]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('csv_schema_definitions', 'telemetry', @operation, CURRENT_USER)
    END
GO

-- [405] telemetry.tr_daily_summaries_audit ON telemetry.daily_summaries
GO
-- [1093] telemetry.tr_daily_summaries_audit (TRIGGER)
ALTER TRIGGER [telemetry].[tr_daily_summaries_audit] ON [telemetry].[daily_summaries]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('daily_summaries', 'telemetry', @operation, CURRENT_USER)
    END
GO

-- [406] telemetry.tr_data_points_audit ON telemetry.data_points
GO
-- [1094] telemetry.tr_data_points_audit (TRIGGER)
ALTER TRIGGER [telemetry].[tr_data_points_audit] ON [telemetry].[data_points]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('data_points', 'telemetry', @operation, CURRENT_USER)
    END
GO

-- [407] telemetry.tr_device_registry_audit ON telemetry.device_registry
GO
-- [1095] telemetry.tr_device_registry_audit (TRIGGER)
ALTER TRIGGER [telemetry].[tr_device_registry_audit] ON [telemetry].[device_registry]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('device_registry', 'telemetry', @operation, CURRENT_USER)
    END
GO

-- [408] telemetry.tr_energy_per_cycle_audit ON telemetry.energy_per_cycle
GO
-- [1096] telemetry.tr_energy_per_cycle_audit (TRIGGER)
ALTER TRIGGER [telemetry].[tr_energy_per_cycle_audit] ON [telemetry].[energy_per_cycle]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('energy_per_cycle', 'telemetry', @operation, CURRENT_USER)
    END
GO

-- [409] telemetry.tr_metric_definitions_audit ON telemetry.metric_definitions
GO
-- [1097] telemetry.tr_metric_definitions_audit (TRIGGER)
ALTER TRIGGER [telemetry].[tr_metric_definitions_audit] ON [telemetry].[metric_definitions]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('metric_definitions', 'telemetry', @operation, CURRENT_USER)
    END
GO

-- [410] telemetry.tr_oee_shifts_audit ON telemetry.oee_shifts
GO
-- [1098] telemetry.tr_oee_shifts_audit (TRIGGER)
ALTER TRIGGER [telemetry].[tr_oee_shifts_audit] ON [telemetry].[oee_shifts]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('oee_shifts', 'telemetry', @operation, CURRENT_USER)
    END
GO

-- [411] telemetry.tr_press_configurations_audit ON telemetry.press_configurations
GO
-- [1099] telemetry.tr_press_configurations_audit (TRIGGER)
ALTER TRIGGER [telemetry].[tr_press_configurations_audit] ON [telemetry].[press_configurations]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('press_configurations', 'telemetry', @operation, CURRENT_USER)
    END
GO

-- [412] telemetry.tr_press_curve_profiles_audit ON telemetry.press_curve_profiles
GO
-- [1100] telemetry.tr_press_curve_profiles_audit (TRIGGER)
ALTER TRIGGER [telemetry].[tr_press_curve_profiles_audit] ON [telemetry].[press_curve_profiles]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('press_curve_profiles', 'telemetry', @operation, CURRENT_USER)
    END
GO

-- [413] telemetry.tr_raw_file_registry_audit ON telemetry.raw_file_registry
GO
-- [1101] telemetry.tr_raw_file_registry_audit (TRIGGER)
ALTER TRIGGER [telemetry].[tr_raw_file_registry_audit] ON [telemetry].[raw_file_registry]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('raw_file_registry', 'telemetry', @operation, CURRENT_USER)
    END
GO

-- [414] telemetry.tr_vibration_readings_audit ON telemetry.vibration_readings
GO
-- [1102] telemetry.tr_vibration_readings_audit (TRIGGER)
ALTER TRIGGER [telemetry].[tr_vibration_readings_audit] ON [telemetry].[vibration_readings]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row

        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('vibration_readings', 'telemetry', @operation, CURRENT_USER)
    END
GO

-- Registro migration_history
INSERT INTO dbo.migration_history
    (version, script_name, checksum, applied_by, applied_at, success)
VALUES
    (412, 'V412_fix_audit_triggers_global_zero_rowcount.sql',
     'sha256:pending', SYSTEM_USER, SYSDATETIME(), 1);
GO

PRINT 'V412 OK: 414 triggers patcheados, 218 ya tenían guard.';
GO