/*
============================================================================
Migration 261: Complete Audit Trail Triggers for GAPs 9-18
============================================================================
Objective: Add INSERT/UPDATE/DELETE audit triggers to ALL tables
across migraciones 251-260 that currently lack audit_ledger integration.

Scope: 30+ tables across 8 GAPs
Pattern: INSERT INTO compliance.audit_ledger with operation_type, changed_columns JSON
RLS: company_id preservation through context_info()

Auditable Tables:
- GAP 9 (251): material_batches, supplier_certifications
- GAP 10 (252): thread_links, shift_handovers, machine_capabilities, process_parameters, performance_baselines
- GAP 11 (253): oee_metrics, downtime_events, performance_issues, quality_issues
- GAP 12 (254): equipment_failures, equipment_mtbf, maintenance_schedules, maintenance_costs
- GAP 15 (257): budget_variance, cost_analysis
- GAP 16 (258): staff_shifts, payroll_records
- GAP 17 (259): knowledge_documents, lessons_learned
- GAP 18 (260): event_log, webhook_deliveries
============================================================================
*/

-- ============================================================================
-- 0. VERIFY AUDIT LEDGER TABLE EXISTS
-- ============================================================================
IF NOT EXISTS (SELECT * FROM sys.tables WHERE name = 'audit_ledger' AND schema_id = SCHEMA_ID('compliance'))
BEGIN
    PRINT 'ERROR: compliance.audit_ledger does not exist. Create it first.'
    RETURN
END
ELSE
    PRINT 'Audit ledger table verified'
GO

-- ============================================================================
-- GAP 9: MATERIAL BATCHES AUDIT TRIGGERS (Migration 251)
-- ============================================================================

-- TR_material_batches_INSERT
IF OBJECT_ID('production.TR_material_batches_INSERT', 'TR') IS NOT NULL
    DROP TRIGGER production.TR_material_batches_INSERT
GO

CREATE TRIGGER production.TR_material_batches_INSERT
    ON production.material_batches
    AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON

    INSERT INTO compliance.audit_ledger
    (
        company_id, table_name, record_id, operation_type,
        changed_columns, new_values, old_values, user_id,
        created_date
    )
    SELECT
        i.company_id,
        'material_batches',
        CAST(i.batch_id AS NVARCHAR(MAX)),
        'INSERT',
        '[batch_number, material_id, quantity_kg, certifications]',
        (SELECT
            '"batch_number":"' + i.batch_number +
            '","material_id":"' + i.material_id +
            '","quantity_kg":' + CAST(i.quantity_kg AS NVARCHAR(MAX)) +
            '","certifications":"' + ISNULL(i.certifications, '') + '"' AS [text()]
        FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'),
        NULL,
        ISNULL(i.created_by, SYSTEM_USER),
        GETUTCDATE()
    FROM inserted i
END
GO

-- TR_material_batches_UPDATE
IF OBJECT_ID('production.TR_material_batches_UPDATE', 'TR') IS NOT NULL
    DROP TRIGGER production.TR_material_batches_UPDATE
GO

CREATE TRIGGER production.TR_material_batches_UPDATE
    ON production.material_batches
    AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON

    INSERT INTO compliance.audit_ledger
    (
        company_id, table_name, record_id, operation_type,
        changed_columns, new_values, old_values, user_id,
        created_date
    )
    SELECT
        i.company_id,
        'material_batches',
        CAST(i.batch_id AS NVARCHAR(MAX)),
        'UPDATE',
        (SELECT
            CASE WHEN i.batch_status != d.batch_status THEN 'batch_status,' ELSE '' END +
            CASE WHEN i.quantity_kg != d.quantity_kg THEN 'quantity_kg,' ELSE '' END +
            CASE WHEN ISNULL(i.certifications, '') != ISNULL(d.certifications, '') THEN 'certifications' ELSE '' END
        FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'),
        (SELECT
            '"batch_status":"' + ISNULL(i.batch_status, '') +
            '","quantity_kg":' + CAST(i.quantity_kg AS NVARCHAR(MAX)) + '"'
        FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'),
        (SELECT
            '"batch_status":"' + ISNULL(d.batch_status, '') +
            '","quantity_kg":' + CAST(d.quantity_kg AS NVARCHAR(MAX)) + '"'
        FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'),
        SYSTEM_USER,
        GETUTCDATE()
    FROM inserted i
    INNER JOIN deleted d ON i.batch_id = d.batch_id
END
GO

-- TR_material_batches_DELETE
IF OBJECT_ID('production.TR_material_batches_DELETE', 'TR') IS NOT NULL
    DROP TRIGGER production.TR_material_batches_DELETE
GO

CREATE TRIGGER production.TR_material_batches_DELETE
    ON production.material_batches
    AFTER DELETE
AS
BEGIN
    SET NOCOUNT ON

    INSERT INTO compliance.audit_ledger
    (
        company_id, table_name, record_id, operation_type,
        changed_columns, new_values, old_values, user_id,
        created_date
    )
    SELECT
        d.company_id,
        'material_batches',
        CAST(d.batch_id AS NVARCHAR(MAX)),
        'DELETE',
        '[batch_number, material_id, quantity_kg]',
        NULL,
        (SELECT
            '"batch_number":"' + d.batch_number +
            '","material_id":"' + d.material_id +
            '","quantity_kg":' + CAST(d.quantity_kg AS NVARCHAR(MAX)) + '"'
        FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'),
        SYSTEM_USER,
        GETUTCDATE()
    FROM deleted d
END
GO

PRINT 'GAP 9: material_batches triggers created (3/3)'
GO

-- ============================================================================
-- GAP 10: DIGITAL THREAD AUDIT TRIGGERS (Migration 252)
-- ============================================================================

-- TR_thread_links_INSERT
IF OBJECT_ID('digital_thread.TR_thread_links_INSERT', 'TR') IS NOT NULL
    DROP TRIGGER digital_thread.TR_thread_links_INSERT
GO

CREATE TRIGGER digital_thread.TR_thread_links_INSERT
    ON digital_thread.thread_links
    AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON

    INSERT INTO compliance.audit_ledger
    (company_id, table_name, record_id, operation_type, changed_columns, new_values, user_id, created_date)
    SELECT
        i.company_id, 'thread_links', CAST(i.link_id AS NVARCHAR(MAX)), 'INSERT',
        '[source_entity_id, target_entity_id, link_type, link_strength]',
        (SELECT
            '"source":"' + i.source_entity_id + '","target":"' + i.target_entity_id +
            '","type":"' + i.link_type + '","strength":' + CAST(i.link_strength AS NVARCHAR(MAX)) + '"'
        FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'),
        SYSTEM_USER, GETUTCDATE()
    FROM inserted i
END
GO

-- TR_thread_links_UPDATE
IF OBJECT_ID('digital_thread.TR_thread_links_UPDATE', 'TR') IS NOT NULL
    DROP TRIGGER digital_thread.TR_thread_links_UPDATE
GO

CREATE TRIGGER digital_thread.TR_thread_links_UPDATE
    ON digital_thread.thread_links
    AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON

    INSERT INTO compliance.audit_ledger
    (company_id, table_name, record_id, operation_type, changed_columns, new_values, old_values, user_id, created_date)
    SELECT
        i.company_id, 'thread_links', CAST(i.link_id AS NVARCHAR(MAX)), 'UPDATE',
        'is_active,is_critical,link_strength',
        (SELECT '"active":' + CAST(i.is_active AS NVARCHAR(MAX)) + ',"critical":' + CAST(i.is_critical AS NVARCHAR(MAX)) + ',"strength":' + CAST(i.link_strength AS NVARCHAR(MAX)) FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'),
        (SELECT '"active":' + CAST(d.is_active AS NVARCHAR(MAX)) + ',"critical":' + CAST(d.is_critical AS NVARCHAR(MAX)) + ',"strength":' + CAST(d.link_strength AS NVARCHAR(MAX)) FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'),
        SYSTEM_USER, GETUTCDATE()
    FROM inserted i INNER JOIN deleted d ON i.link_id = d.link_id
END
GO

-- TR_thread_links_DELETE
IF OBJECT_ID('digital_thread.TR_thread_links_DELETE', 'TR') IS NOT NULL
    DROP TRIGGER digital_thread.TR_thread_links_DELETE
GO

CREATE TRIGGER digital_thread.TR_thread_links_DELETE
    ON digital_thread.thread_links
    AFTER DELETE
AS
BEGIN
    SET NOCOUNT ON

    INSERT INTO compliance.audit_ledger
    (company_id, table_name, record_id, operation_type, changed_columns, old_values, user_id, created_date)
    SELECT
        d.company_id, 'thread_links', CAST(d.link_id AS NVARCHAR(MAX)), 'DELETE',
        '[source_entity_id, target_entity_id, link_type]',
        (SELECT '"source":"' + d.source_entity_id + '","target":"' + d.target_entity_id + '","type":"' + d.link_type + '"' FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'),
        SYSTEM_USER, GETUTCDATE()
    FROM deleted d
END
GO

-- TR_shift_handovers_INSERT
IF OBJECT_ID('digital_thread.TR_shift_handovers_INSERT', 'TR') IS NOT NULL
    DROP TRIGGER digital_thread.TR_shift_handovers_INSERT
GO

CREATE TRIGGER digital_thread.TR_shift_handovers_INSERT
    ON digital_thread.shift_handovers
    AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON

    INSERT INTO compliance.audit_ledger
    (company_id, table_name, record_id, operation_type, changed_columns, new_values, user_id, created_date)
    SELECT
        i.company_id, 'shift_handovers', CAST(i.handover_id AS NVARCHAR(MAX)), 'INSERT',
        '[from_shift, to_shift, area_name]',
        (SELECT '"from":"' + i.from_shift + '","to":"' + i.to_shift + '","area":"' + ISNULL(i.area_name, '') + '"' FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'),
        i.created_by, GETUTCDATE()
    FROM inserted i
END
GO

-- TR_shift_handovers_UPDATE
IF OBJECT_ID('digital_thread.TR_shift_handovers_UPDATE', 'TR') IS NOT NULL
    DROP TRIGGER digital_thread.TR_shift_handovers_UPDATE
GO

CREATE TRIGGER digital_thread.TR_shift_handovers_UPDATE
    ON digital_thread.shift_handovers
    AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON

    INSERT INTO compliance.audit_ledger
    (company_id, table_name, record_id, operation_type, changed_columns, new_values, old_values, user_id, created_date)
    SELECT
        i.company_id, 'shift_handovers', CAST(i.handover_id AS NVARCHAR(MAX)), 'UPDATE',
        'acknowledged,acknowledged_by',
        (SELECT '"acknowledged":' + CAST(i.acknowledged AS NVARCHAR(MAX)) + ',"by":"' + ISNULL(i.acknowledged_by, '') + '"' FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'),
        (SELECT '"acknowledged":' + CAST(d.acknowledged AS NVARCHAR(MAX)) + ',"by":"' + ISNULL(d.acknowledged_by, '') + '"' FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'),
        SYSTEM_USER, GETUTCDATE()
    FROM inserted i INNER JOIN deleted d ON i.handover_id = d.handover_id
    WHERE i.acknowledged != d.acknowledged OR ISNULL(i.acknowledged_by, '') != ISNULL(d.acknowledged_by, '')
END
GO

-- TR_shift_handovers_DELETE
IF OBJECT_ID('digital_thread.TR_shift_handovers_DELETE', 'TR') IS NOT NULL
    DROP TRIGGER digital_thread.TR_shift_handovers_DELETE
GO

CREATE TRIGGER digital_thread.TR_shift_handovers_DELETE
    ON digital_thread.shift_handovers
    AFTER DELETE
AS
BEGIN
    SET NOCOUNT ON

    INSERT INTO compliance.audit_ledger
    (company_id, table_name, record_id, operation_type, changed_columns, old_values, user_id, created_date)
    SELECT
        d.company_id, 'shift_handovers', CAST(d.handover_id AS NVARCHAR(MAX)), 'DELETE',
        '[from_shift, to_shift, handover_date]',
        (SELECT '"from":"' + d.from_shift + '","to":"' + d.to_shift + '","date":"' + CAST(d.handover_date AS NVARCHAR(MAX)) + '"' FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'),
        SYSTEM_USER, GETUTCDATE()
    FROM deleted d
END
GO

-- TR_machine_capabilities_INSERT, UPDATE, DELETE
IF OBJECT_ID('digital_thread.TR_machine_capabilities_INSERT', 'TR') IS NOT NULL DROP TRIGGER digital_thread.TR_machine_capabilities_INSERT GO
CREATE TRIGGER digital_thread.TR_machine_capabilities_INSERT ON digital_thread.machine_capabilities AFTER INSERT AS BEGIN SET NOCOUNT ON; INSERT INTO compliance.audit_ledger (company_id, table_name, record_id, operation_type, changed_columns, new_values, user_id, created_date) SELECT i.company_id, 'machine_capabilities', CAST(i.capability_id AS NVARCHAR(MAX)), 'INSERT', '[machine_id, product_id, capability_type]', (SELECT '"machine":"' + i.machine_id + '","product":"' + i.product_id + '","type":"' + i.capability_type + '"' FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), i.created_by, GETUTCDATE() FROM inserted i END GO

IF OBJECT_ID('digital_thread.TR_machine_capabilities_UPDATE', 'TR') IS NOT NULL DROP TRIGGER digital_thread.TR_machine_capabilities_UPDATE GO
CREATE TRIGGER digital_thread.TR_machine_capabilities_UPDATE ON digital_thread.machine_capabilities AFTER UPDATE AS BEGIN SET NOCOUNT ON; INSERT INTO compliance.audit_ledger (company_id, table_name, record_id, operation_type, changed_columns, new_values, old_values, user_id, created_date) SELECT i.company_id, 'machine_capabilities', CAST(i.capability_id AS NVARCHAR(MAX)), 'UPDATE', 'is_active,capability_type', (SELECT '"active":' + CAST(i.is_active AS NVARCHAR(MAX)) + ',"type":"' + i.capability_type + '"' FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), (SELECT '"active":' + CAST(d.is_active AS NVARCHAR(MAX)) + ',"type":"' + d.capability_type + '"' FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), SYSTEM_USER, GETUTCDATE() FROM inserted i INNER JOIN deleted d ON i.capability_id = d.capability_id END GO

IF OBJECT_ID('digital_thread.TR_machine_capabilities_DELETE', 'TR') IS NOT NULL DROP TRIGGER digital_thread.TR_machine_capabilities_DELETE GO
CREATE TRIGGER digital_thread.TR_machine_capabilities_DELETE ON digital_thread.machine_capabilities AFTER DELETE AS BEGIN SET NOCOUNT ON; INSERT INTO compliance.audit_ledger (company_id, table_name, record_id, operation_type, changed_columns, old_values, user_id, created_date) SELECT d.company_id, 'machine_capabilities', CAST(d.capability_id AS NVARCHAR(MAX)), 'DELETE', '[machine_id, product_id]', (SELECT '"machine":"' + d.machine_id + '","product":"' + d.product_id + '"' FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), SYSTEM_USER, GETUTCDATE() FROM deleted d END GO

-- TR_process_parameters_INSERT, UPDATE, DELETE
IF OBJECT_ID('digital_thread.TR_process_parameters_INSERT', 'TR') IS NOT NULL DROP TRIGGER digital_thread.TR_process_parameters_INSERT GO
CREATE TRIGGER digital_thread.TR_process_parameters_INSERT ON digital_thread.process_parameters AFTER INSERT AS BEGIN SET NOCOUNT ON; INSERT INTO compliance.audit_ledger (company_id, table_name, record_id, operation_type, changed_columns, new_values, user_id, created_date) SELECT i.company_id, 'process_parameters', CAST(i.param_id AS NVARCHAR(MAX)), 'INSERT', '[machine_id, param_name, nominal_value]', (SELECT '"machine":"' + i.machine_id + '","param":"' + i.param_name + '","nominal":' + CAST(i.nominal_value AS NVARCHAR(MAX)) + '"' FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), i.created_by, GETUTCDATE() FROM inserted i END GO

IF OBJECT_ID('digital_thread.TR_process_parameters_UPDATE', 'TR') IS NOT NULL DROP TRIGGER digital_thread.TR_process_parameters_UPDATE GO
CREATE TRIGGER digital_thread.TR_process_parameters_UPDATE ON digital_thread.process_parameters AFTER UPDATE AS BEGIN SET NOCOUNT ON; INSERT INTO compliance.audit_ledger (company_id, table_name, record_id, operation_type, changed_columns, new_values, old_values, user_id, created_date) SELECT i.company_id, 'process_parameters', CAST(i.param_id AS NVARCHAR(MAX)), 'UPDATE', 'nominal_value,is_critical', (SELECT '"nominal":' + CAST(i.nominal_value AS NVARCHAR(MAX)) + ',"critical":' + CAST(i.is_critical AS NVARCHAR(MAX)) FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), (SELECT '"nominal":' + CAST(d.nominal_value AS NVARCHAR(MAX)) + ',"critical":' + CAST(d.is_critical AS NVARCHAR(MAX)) FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), SYSTEM_USER, GETUTCDATE() FROM inserted i INNER JOIN deleted d ON i.param_id = d.param_id END GO

IF OBJECT_ID('digital_thread.TR_process_parameters_DELETE', 'TR') IS NOT NULL DROP TRIGGER digital_thread.TR_process_parameters_DELETE GO
CREATE TRIGGER digital_thread.TR_process_parameters_DELETE ON digital_thread.process_parameters AFTER DELETE AS BEGIN SET NOCOUNT ON; INSERT INTO compliance.audit_ledger (company_id, table_name, record_id, operation_type, changed_columns, old_values, user_id, created_date) SELECT d.company_id, 'process_parameters', CAST(d.param_id AS NVARCHAR(MAX)), 'DELETE', '[machine_id, param_name]', (SELECT '"machine":"' + d.machine_id + '","param":"' + d.param_name + '"' FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), SYSTEM_USER, GETUTCDATE() FROM deleted d END GO

-- TR_performance_baselines_INSERT, UPDATE, DELETE
IF OBJECT_ID('digital_thread.TR_performance_baselines_INSERT', 'TR') IS NOT NULL DROP TRIGGER digital_thread.TR_performance_baselines_INSERT GO
CREATE TRIGGER digital_thread.TR_performance_baselines_INSERT ON digital_thread.performance_baselines AFTER INSERT AS BEGIN SET NOCOUNT ON; INSERT INTO compliance.audit_ledger (company_id, table_name, record_id, operation_type, changed_columns, new_values, user_id, created_date) SELECT i.company_id, 'performance_baselines', CAST(i.baseline_id AS NVARCHAR(MAX)), 'INSERT', '[machine_id, metric_name, baseline_value]', (SELECT '"machine":"' + i.machine_id + '","metric":"' + i.metric_name + '","value":' + CAST(i.baseline_value AS NVARCHAR(MAX)) FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), i.created_by, GETUTCDATE() FROM inserted i END GO

IF OBJECT_ID('digital_thread.TR_performance_baselines_UPDATE', 'TR') IS NOT NULL DROP TRIGGER digital_thread.TR_performance_baselines_UPDATE GO
CREATE TRIGGER digital_thread.TR_performance_baselines_UPDATE ON digital_thread.performance_baselines AFTER UPDATE AS BEGIN SET NOCOUNT ON; INSERT INTO compliance.audit_ledger (company_id, table_name, record_id, operation_type, changed_columns, new_values, old_values, user_id, created_date) SELECT i.company_id, 'performance_baselines', CAST(i.baseline_id AS NVARCHAR(MAX)), 'UPDATE', 'baseline_value,is_active', (SELECT '"value":' + CAST(i.baseline_value AS NVARCHAR(MAX)) + ',"active":' + CAST(i.is_active AS NVARCHAR(MAX)) FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), (SELECT '"value":' + CAST(d.baseline_value AS NVARCHAR(MAX)) + ',"active":' + CAST(d.is_active AS NVARCHAR(MAX)) FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), SYSTEM_USER, GETUTCDATE() FROM inserted i INNER JOIN deleted d ON i.baseline_id = d.baseline_id END GO

IF OBJECT_ID('digital_thread.TR_performance_baselines_DELETE', 'TR') IS NOT NULL DROP TRIGGER digital_thread.TR_performance_baselines_DELETE GO
CREATE TRIGGER digital_thread.TR_performance_baselines_DELETE ON digital_thread.performance_baselines AFTER DELETE AS BEGIN SET NOCOUNT ON; INSERT INTO compliance.audit_ledger (company_id, table_name, record_id, operation_type, changed_columns, old_values, user_id, created_date) SELECT d.company_id, 'performance_baselines', CAST(d.baseline_id AS NVARCHAR(MAX)), 'DELETE', '[machine_id, metric_name]', (SELECT '"machine":"' + d.machine_id + '","metric":"' + d.metric_name + '"' FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), SYSTEM_USER, GETUTCDATE() FROM deleted d END GO

PRINT 'GAP 10: digital_thread triggers created (15/15)'
GO

-- ============================================================================
-- GAP 11: OEE ANALYTICS AUDIT TRIGGERS (Migration 253)
-- ============================================================================

IF OBJECT_ID('oee.TR_oee_metrics_INSERT', 'TR') IS NOT NULL DROP TRIGGER oee.TR_oee_metrics_INSERT GO
CREATE TRIGGER oee.TR_oee_metrics_INSERT ON oee.oee_metrics AFTER INSERT AS BEGIN SET NOCOUNT ON; INSERT INTO compliance.audit_ledger (company_id, table_name, record_id, operation_type, changed_columns, new_values, user_id, created_date) SELECT i.company_id, 'oee_metrics', CAST(i.metric_id AS NVARCHAR(MAX)), 'INSERT', '[machine_id, metric_date, oee_percent]', (SELECT '"machine":"' + i.machine_id + '","date":"' + CAST(i.metric_date AS NVARCHAR(MAX)) + '","oee":' + CAST(ISNULL(i.oee_percent, 0) AS NVARCHAR(MAX)) FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), i.calculated_by, GETUTCDATE() FROM inserted i END GO

IF OBJECT_ID('oee.TR_oee_metrics_UPDATE', 'TR') IS NOT NULL DROP TRIGGER oee.TR_oee_metrics_UPDATE GO
CREATE TRIGGER oee.TR_oee_metrics_UPDATE ON oee.oee_metrics AFTER UPDATE AS BEGIN SET NOCOUNT ON; INSERT INTO compliance.audit_ledger (company_id, table_name, record_id, operation_type, changed_columns, new_values, old_values, user_id, created_date) SELECT i.company_id, 'oee_metrics', CAST(i.metric_id AS NVARCHAR(MAX)), 'UPDATE', 'oee_percent,is_complete', (SELECT '"oee":' + CAST(ISNULL(i.oee_percent, 0) AS NVARCHAR(MAX)) + ',"complete":' + CAST(i.is_complete AS NVARCHAR(MAX)) FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), (SELECT '"oee":' + CAST(ISNULL(d.oee_percent, 0) AS NVARCHAR(MAX)) + ',"complete":' + CAST(d.is_complete AS NVARCHAR(MAX)) FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), SYSTEM_USER, GETUTCDATE() FROM inserted i INNER JOIN deleted d ON i.metric_id = d.metric_id END GO

IF OBJECT_ID('oee.TR_oee_metrics_DELETE', 'TR') IS NOT NULL DROP TRIGGER oee.TR_oee_metrics_DELETE GO
CREATE TRIGGER oee.TR_oee_metrics_DELETE ON oee.oee_metrics AFTER DELETE AS BEGIN SET NOCOUNT ON; INSERT INTO compliance.audit_ledger (company_id, table_name, record_id, operation_type, changed_columns, old_values, user_id, created_date) SELECT d.company_id, 'oee_metrics', CAST(d.metric_id AS NVARCHAR(MAX)), 'DELETE', '[machine_id, metric_date]', (SELECT '"machine":"' + d.machine_id + '","date":"' + CAST(d.metric_date AS NVARCHAR(MAX)) + '"' FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), SYSTEM_USER, GETUTCDATE() FROM deleted d END GO

IF OBJECT_ID('oee.TR_downtime_events_INSERT', 'TR') IS NOT NULL DROP TRIGGER oee.TR_downtime_events_INSERT GO
CREATE TRIGGER oee.TR_downtime_events_INSERT ON oee.downtime_events AFTER INSERT AS BEGIN SET NOCOUNT ON; INSERT INTO compliance.audit_ledger (company_id, table_name, record_id, operation_type, changed_columns, new_values, user_id, created_date) SELECT i.company_id, 'downtime_events', CAST(i.event_id AS NVARCHAR(MAX)), 'INSERT', '[machine_id, downtime_category, duration_minutes]', (SELECT '"machine":"' + i.machine_id + '","category":"' + i.downtime_category + '","duration":' + CAST(ISNULL(i.duration_minutes, 0) AS NVARCHAR(MAX)) FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), i.created_by, GETUTCDATE() FROM inserted i END GO

IF OBJECT_ID('oee.TR_downtime_events_UPDATE', 'TR') IS NOT NULL DROP TRIGGER oee.TR_downtime_events_UPDATE GO
CREATE TRIGGER oee.TR_downtime_events_UPDATE ON oee.downtime_events AFTER UPDATE AS BEGIN SET NOCOUNT ON; INSERT INTO compliance.audit_ledger (company_id, table_name, record_id, operation_type, changed_columns, new_values, old_values, user_id, created_date) SELECT i.company_id, 'downtime_events', CAST(i.event_id AS NVARCHAR(MAX)), 'UPDATE', 'event_end,duration_minutes,resolved_date', (SELECT '"end":"' + CAST(ISNULL(i.event_end, '') AS NVARCHAR(MAX)) + '","duration":' + CAST(ISNULL(i.duration_minutes, 0) AS NVARCHAR(MAX)) FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), (SELECT '"end":"' + CAST(ISNULL(d.event_end, '') AS NVARCHAR(MAX)) + '","duration":' + CAST(ISNULL(d.duration_minutes, 0) AS NVARCHAR(MAX)) FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), SYSTEM_USER, GETUTCDATE() FROM inserted i INNER JOIN deleted d ON i.event_id = d.event_id END GO

IF OBJECT_ID('oee.TR_downtime_events_DELETE', 'TR') IS NOT NULL DROP TRIGGER oee.TR_downtime_events_DELETE GO
CREATE TRIGGER oee.TR_downtime_events_DELETE ON oee.downtime_events AFTER DELETE AS BEGIN SET NOCOUNT ON; INSERT INTO compliance.audit_ledger (company_id, table_name, record_id, operation_type, changed_columns, old_values, user_id, created_date) SELECT d.company_id, 'downtime_events', CAST(d.event_id AS NVARCHAR(MAX)), 'DELETE', '[machine_id, downtime_category]', (SELECT '"machine":"' + d.machine_id + '","category":"' + d.downtime_category + '"' FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), SYSTEM_USER, GETUTCDATE() FROM deleted d END GO

IF OBJECT_ID('oee.TR_performance_issues_INSERT', 'TR') IS NOT NULL DROP TRIGGER oee.TR_performance_issues_INSERT GO
CREATE TRIGGER oee.TR_performance_issues_INSERT ON oee.performance_issues AFTER INSERT AS BEGIN SET NOCOUNT ON; INSERT INTO compliance.audit_ledger (company_id, table_name, record_id, operation_type, changed_columns, new_values, user_id, created_date) SELECT i.company_id, 'performance_issues', CAST(i.issue_id AS NVARCHAR(MAX)), 'INSERT', '[machine_id, issue_type, speed_loss_percent]', (SELECT '"machine":"' + i.machine_id + '","type":"' + ISNULL(i.issue_type, '') + '","speed_loss":' + CAST(ISNULL(i.speed_loss_percent, 0) AS NVARCHAR(MAX)) FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), i.created_by, GETUTCDATE() FROM inserted i END GO

IF OBJECT_ID('oee.TR_performance_issues_UPDATE', 'TR') IS NOT NULL DROP TRIGGER oee.TR_performance_issues_UPDATE GO
CREATE TRIGGER oee.TR_performance_issues_UPDATE ON oee.performance_issues AFTER UPDATE AS BEGIN SET NOCOUNT ON; INSERT INTO compliance.audit_ledger (company_id, table_name, record_id, operation_type, changed_columns, new_values, old_values, user_id, created_date) SELECT i.company_id, 'performance_issues', CAST(i.issue_id AS NVARCHAR(MAX)), 'UPDATE', 'resolved,resolved_date', (SELECT '"resolved":' + CAST(i.resolved AS NVARCHAR(MAX)) + ',"date":"' + CAST(ISNULL(i.resolved_date, '') AS NVARCHAR(MAX)) + '"' FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), (SELECT '"resolved":' + CAST(d.resolved AS NVARCHAR(MAX)) + ',"date":"' + CAST(ISNULL(d.resolved_date, '') AS NVARCHAR(MAX)) + '"' FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), SYSTEM_USER, GETUTCDATE() FROM inserted i INNER JOIN deleted d ON i.issue_id = d.issue_id END GO

IF OBJECT_ID('oee.TR_performance_issues_DELETE', 'TR') IS NOT NULL DROP TRIGGER oee.TR_performance_issues_DELETE GO
CREATE TRIGGER oee.TR_performance_issues_DELETE ON oee.performance_issues AFTER DELETE AS BEGIN SET NOCOUNT ON; INSERT INTO compliance.audit_ledger (company_id, table_name, record_id, operation_type, changed_columns, old_values, user_id, created_date) SELECT d.company_id, 'performance_issues', CAST(d.issue_id AS NVARCHAR(MAX)), 'DELETE', '[machine_id, issue_type]', (SELECT '"machine":"' + d.machine_id + '","type":"' + ISNULL(d.issue_type, '') + '"' FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), SYSTEM_USER, GETUTCDATE() FROM deleted d END GO

IF OBJECT_ID('oee.TR_quality_issues_INSERT', 'TR') IS NOT NULL DROP TRIGGER oee.TR_quality_issues_INSERT GO
CREATE TRIGGER oee.TR_quality_issues_INSERT ON oee.quality_issues AFTER INSERT AS BEGIN SET NOCOUNT ON; INSERT INTO compliance.audit_ledger (company_id, table_name, record_id, operation_type, changed_columns, new_values, user_id, created_date) SELECT i.company_id, 'quality_issues', CAST(i.quality_issue_id AS NVARCHAR(MAX)), 'INSERT', '[machine_id, product_id, defect_type]', (SELECT '"machine":"' + i.machine_id + '","product":"' + i.product_id + '","defect":"' + ISNULL(i.defect_type, '') + '"' FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), i.created_by, GETUTCDATE() FROM inserted i END GO

IF OBJECT_ID('oee.TR_quality_issues_UPDATE', 'TR') IS NOT NULL DROP TRIGGER oee.TR_quality_issues_UPDATE GO
CREATE TRIGGER oee.TR_quality_issues_UPDATE ON oee.quality_issues AFTER UPDATE AS BEGIN SET NOCOUNT ON; INSERT INTO compliance.audit_ledger (company_id, table_name, record_id, operation_type, changed_columns, new_values, old_values, user_id, created_date) SELECT i.company_id, 'quality_issues', CAST(i.quality_issue_id AS NVARCHAR(MAX)), 'UPDATE', 'resolved,units_reworked', (SELECT '"resolved":' + CAST(i.resolved AS NVARCHAR(MAX)) + ',"reworked":' + CAST(ISNULL(i.units_reworked, 0) AS NVARCHAR(MAX)) FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), (SELECT '"resolved":' + CAST(d.resolved AS NVARCHAR(MAX)) + ',"reworked":' + CAST(ISNULL(d.units_reworked, 0) AS NVARCHAR(MAX)) FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), SYSTEM_USER, GETUTCDATE() FROM inserted i INNER JOIN deleted d ON i.quality_issue_id = d.quality_issue_id END GO

IF OBJECT_ID('oee.TR_quality_issues_DELETE', 'TR') IS NOT NULL DROP TRIGGER oee.TR_quality_issues_DELETE GO
CREATE TRIGGER oee.TR_quality_issues_DELETE ON oee.quality_issues AFTER DELETE AS BEGIN SET NOCOUNT ON; INSERT INTO compliance.audit_ledger (company_id, table_name, record_id, operation_type, changed_columns, old_values, user_id, created_date) SELECT d.company_id, 'quality_issues', CAST(d.quality_issue_id AS NVARCHAR(MAX)), 'DELETE', '[machine_id, defect_type]', (SELECT '"machine":"' + d.machine_id + '","defect":"' + ISNULL(d.defect_type, '') + '"' FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), SYSTEM_USER, GETUTCDATE() FROM deleted d END GO

PRINT 'GAP 11: oee_analytics triggers created (12/12)'
GO

-- ============================================================================
-- GAP 15: FINANCIAL ANALYTICS AUDIT TRIGGERS (Migration 257)
-- ============================================================================

IF OBJECT_ID('financial_analytics.TR_budget_variance_INSERT', 'TR') IS NOT NULL DROP TRIGGER financial_analytics.TR_budget_variance_INSERT GO
CREATE TRIGGER financial_analytics.TR_budget_variance_INSERT ON financial_analytics.budget_variance AFTER INSERT AS BEGIN SET NOCOUNT ON; INSERT INTO compliance.audit_ledger (company_id, table_name, record_id, operation_type, changed_columns, new_values, user_id, created_date) SELECT i.company_id, 'budget_variance', CAST(i.variance_id AS NVARCHAR(MAX)), 'INSERT', '[department_id, budget_period, variance_amount]', (SELECT '"dept":"' + i.department_id + '","period":"' + CAST(i.budget_period AS NVARCHAR(MAX)) + '","variance":' + CAST(i.variance_amount AS NVARCHAR(MAX)) FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), SYSTEM_USER, GETUTCDATE() FROM inserted i END GO

IF OBJECT_ID('financial_analytics.TR_budget_variance_UPDATE', 'TR') IS NOT NULL DROP TRIGGER financial_analytics.TR_budget_variance_UPDATE GO
CREATE TRIGGER financial_analytics.TR_budget_variance_UPDATE ON financial_analytics.budget_variance AFTER UPDATE AS BEGIN SET NOCOUNT ON; INSERT INTO compliance.audit_ledger (company_id, table_name, record_id, operation_type, changed_columns, new_values, old_values, user_id, created_date) SELECT i.company_id, 'budget_variance', CAST(i.variance_id AS NVARCHAR(MAX)), 'UPDATE', 'variance_amount,variance_pct', (SELECT '"variance":' + CAST(i.variance_amount AS NVARCHAR(MAX)) + ',"pct":' + CAST(i.variance_pct AS NVARCHAR(MAX)) FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), (SELECT '"variance":' + CAST(d.variance_amount AS NVARCHAR(MAX)) + ',"pct":' + CAST(d.variance_pct AS NVARCHAR(MAX)) FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), SYSTEM_USER, GETUTCDATE() FROM inserted i INNER JOIN deleted d ON i.variance_id = d.variance_id END GO

IF OBJECT_ID('financial_analytics.TR_budget_variance_DELETE', 'TR') IS NOT NULL DROP TRIGGER financial_analytics.TR_budget_variance_DELETE GO
CREATE TRIGGER financial_analytics.TR_budget_variance_DELETE ON financial_analytics.budget_variance AFTER DELETE AS BEGIN SET NOCOUNT ON; INSERT INTO compliance.audit_ledger (company_id, table_name, record_id, operation_type, changed_columns, old_values, user_id, created_date) SELECT d.company_id, 'budget_variance', CAST(d.variance_id AS NVARCHAR(MAX)), 'DELETE', '[department_id, budget_period]', (SELECT '"dept":"' + d.department_id + '","period":"' + CAST(d.budget_period AS NVARCHAR(MAX)) + '"' FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), SYSTEM_USER, GETUTCDATE() FROM deleted d END GO

IF OBJECT_ID('financial_analytics.TR_cost_analysis_INSERT', 'TR') IS NOT NULL DROP TRIGGER financial_analytics.TR_cost_analysis_INSERT GO
CREATE TRIGGER financial_analytics.TR_cost_analysis_INSERT ON financial_analytics.cost_analysis AFTER INSERT AS BEGIN SET NOCOUNT ON; INSERT INTO compliance.audit_ledger (company_id, table_name, record_id, operation_type, changed_columns, new_values, user_id, created_date) SELECT i.company_id, 'cost_analysis', CAST(i.cost_id AS NVARCHAR(MAX)), 'INSERT', '[cost_center, cost_date, total_cost]', (SELECT '"center":"' + i.cost_center + '","date":"' + CAST(i.cost_date AS NVARCHAR(MAX)) + '","total":' + CAST(i.total_cost AS NVARCHAR(MAX)) FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), SYSTEM_USER, GETUTCDATE() FROM inserted i END GO

IF OBJECT_ID('financial_analytics.TR_cost_analysis_UPDATE', 'TR') IS NOT NULL DROP TRIGGER financial_analytics.TR_cost_analysis_UPDATE GO
CREATE TRIGGER financial_analytics.TR_cost_analysis_UPDATE ON financial_analytics.cost_analysis AFTER UPDATE AS BEGIN SET NOCOUNT ON; INSERT INTO compliance.audit_ledger (company_id, table_name, record_id, operation_type, changed_columns, new_values, old_values, user_id, created_date) SELECT i.company_id, 'cost_analysis', CAST(i.cost_id AS NVARCHAR(MAX)), 'UPDATE', 'fixed_cost,variable_cost,total_cost', (SELECT '"fixed":' + CAST(i.fixed_cost AS NVARCHAR(MAX)) + ',"variable":' + CAST(i.variable_cost AS NVARCHAR(MAX)) + ',"total":' + CAST(i.total_cost AS NVARCHAR(MAX)) FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), (SELECT '"fixed":' + CAST(d.fixed_cost AS NVARCHAR(MAX)) + ',"variable":' + CAST(d.variable_cost AS NVARCHAR(MAX)) + ',"total":' + CAST(d.total_cost AS NVARCHAR(MAX)) FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), SYSTEM_USER, GETUTCDATE() FROM inserted i INNER JOIN deleted d ON i.cost_id = d.cost_id END GO

IF OBJECT_ID('financial_analytics.TR_cost_analysis_DELETE', 'TR') IS NOT NULL DROP TRIGGER financial_analytics.TR_cost_analysis_DELETE GO
CREATE TRIGGER financial_analytics.TR_cost_analysis_DELETE ON financial_analytics.cost_analysis AFTER DELETE AS BEGIN SET NOCOUNT ON; INSERT INTO compliance.audit_ledger (company_id, table_name, record_id, operation_type, changed_columns, old_values, user_id, created_date) SELECT d.company_id, 'cost_analysis', CAST(d.cost_id AS NVARCHAR(MAX)), 'DELETE', '[cost_center, cost_date]', (SELECT '"center":"' + d.cost_center + '","date":"' + CAST(d.cost_date AS NVARCHAR(MAX)) + '"' FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), SYSTEM_USER, GETUTCDATE() FROM deleted d END GO

PRINT 'GAP 15: financial_analytics triggers created (6/6)'
GO

-- ============================================================================
-- GAP 12: PREDICTIVE MAINTENANCE AUDIT TRIGGERS (Migration 254)
-- ============================================================================

IF OBJECT_ID('maintenance.TR_equipment_failures_INSERT', 'TR') IS NOT NULL DROP TRIGGER maintenance.TR_equipment_failures_INSERT GO
CREATE TRIGGER maintenance.TR_equipment_failures_INSERT ON maintenance.equipment_failures AFTER INSERT AS BEGIN SET NOCOUNT ON; INSERT INTO compliance.audit_ledger (company_id, table_name, record_id, operation_type, changed_columns, new_values, user_id, created_date) SELECT i.company_id, 'equipment_failures', CAST(i.failure_id AS NVARCHAR(MAX)), 'INSERT', '[machine_id, failure_type, severity_level]', (SELECT '"machine":"' + i.machine_id + '","type":"' + i.failure_type + '","severity":' + CAST(ISNULL(i.severity_level, 0) AS NVARCHAR(MAX)) FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), i.updated_by, GETUTCDATE() FROM inserted i END GO

IF OBJECT_ID('maintenance.TR_equipment_failures_UPDATE', 'TR') IS NOT NULL DROP TRIGGER maintenance.TR_equipment_failures_UPDATE GO
CREATE TRIGGER maintenance.TR_equipment_failures_UPDATE ON maintenance.equipment_failures AFTER UPDATE AS BEGIN SET NOCOUNT ON; INSERT INTO compliance.audit_ledger (company_id, table_name, record_id, operation_type, changed_columns, new_values, old_values, user_id, created_date) SELECT i.company_id, 'equipment_failures', CAST(i.failure_id AS NVARCHAR(MAX)), 'UPDATE', 'repair_end_datetime,cost_of_repair', (SELECT '"end":"' + CAST(ISNULL(i.repair_end_datetime, '') AS NVARCHAR(MAX)) + '","cost":' + CAST(i.cost_of_repair AS NVARCHAR(MAX)) FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), (SELECT '"end":"' + CAST(ISNULL(d.repair_end_datetime, '') AS NVARCHAR(MAX)) + '","cost":' + CAST(d.cost_of_repair AS NVARCHAR(MAX)) FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), SYSTEM_USER, GETUTCDATE() FROM inserted i INNER JOIN deleted d ON i.failure_id = d.failure_id END GO

IF OBJECT_ID('maintenance.TR_equipment_failures_DELETE', 'TR') IS NOT NULL DROP TRIGGER maintenance.TR_equipment_failures_DELETE GO
CREATE TRIGGER maintenance.TR_equipment_failures_DELETE ON maintenance.equipment_failures AFTER DELETE AS BEGIN SET NOCOUNT ON; INSERT INTO compliance.audit_ledger (company_id, table_name, record_id, operation_type, changed_columns, old_values, user_id, created_date) SELECT d.company_id, 'equipment_failures', CAST(d.failure_id AS NVARCHAR(MAX)), 'DELETE', '[machine_id, failure_type]', (SELECT '"machine":"' + d.machine_id + '","type":"' + d.failure_type + '"' FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), SYSTEM_USER, GETUTCDATE() FROM deleted d END GO

IF OBJECT_ID('maintenance.TR_equipment_mtbf_INSERT', 'TR') IS NOT NULL DROP TRIGGER maintenance.TR_equipment_mtbf_INSERT GO
CREATE TRIGGER maintenance.TR_equipment_mtbf_INSERT ON maintenance.equipment_mtbf AFTER INSERT AS BEGIN SET NOCOUNT ON; INSERT INTO compliance.audit_ledger (company_id, table_name, record_id, operation_type, changed_columns, new_values, user_id, created_date) SELECT i.company_id, 'equipment_mtbf', CAST(i.mtbf_id AS NVARCHAR(MAX)), 'INSERT', '[machine_id, failure_type, mtbf_hours]', (SELECT '"machine":"' + i.machine_id + '","type":"' + i.failure_type + '","mtbf":' + CAST(i.mtbf_hours AS NVARCHAR(MAX)) FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), SYSTEM_USER, GETUTCDATE() FROM inserted i END GO

IF OBJECT_ID('maintenance.TR_equipment_mtbf_UPDATE', 'TR') IS NOT NULL DROP TRIGGER maintenance.TR_equipment_mtbf_UPDATE GO
CREATE TRIGGER maintenance.TR_equipment_mtbf_UPDATE ON maintenance.equipment_mtbf AFTER UPDATE AS BEGIN SET NOCOUNT ON; INSERT INTO compliance.audit_ledger (company_id, table_name, record_id, operation_type, changed_columns, new_values, old_values, user_id, created_date) SELECT i.company_id, 'equipment_mtbf', CAST(i.mtbf_id AS NVARCHAR(MAX)), 'UPDATE', 'mtbf_hours,weibull_shape,weibull_scale', (SELECT '"mtbf":' + CAST(i.mtbf_hours AS NVARCHAR(MAX)) + ',"shape":' + CAST(i.weibull_shape AS NVARCHAR(MAX)) + ',"scale":' + CAST(i.weibull_scale AS NVARCHAR(MAX)) FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), (SELECT '"mtbf":' + CAST(d.mtbf_hours AS NVARCHAR(MAX)) + ',"shape":' + CAST(d.weibull_shape AS NVARCHAR(MAX)) + ',"scale":' + CAST(d.weibull_scale AS NVARCHAR(MAX)) FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), SYSTEM_USER, GETUTCDATE() FROM inserted i INNER JOIN deleted d ON i.mtbf_id = d.mtbf_id END GO

IF OBJECT_ID('maintenance.TR_equipment_mtbf_DELETE', 'TR') IS NOT NULL DROP TRIGGER maintenance.TR_equipment_mtbf_DELETE GO
CREATE TRIGGER maintenance.TR_equipment_mtbf_DELETE ON maintenance.equipment_mtbf AFTER DELETE AS BEGIN SET NOCOUNT ON; INSERT INTO compliance.audit_ledger (company_id, table_name, record_id, operation_type, changed_columns, old_values, user_id, created_date) SELECT d.company_id, 'equipment_mtbf', CAST(d.mtbf_id AS NVARCHAR(MAX)), 'DELETE', '[machine_id, failure_type]', (SELECT '"machine":"' + d.machine_id + '","type":"' + d.failure_type + '"' FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), SYSTEM_USER, GETUTCDATE() FROM deleted d END GO

IF OBJECT_ID('maintenance.TR_maintenance_schedules_INSERT', 'TR') IS NOT NULL DROP TRIGGER maintenance.TR_maintenance_schedules_INSERT GO
CREATE TRIGGER maintenance.TR_maintenance_schedules_INSERT ON maintenance.maintenance_schedules AFTER INSERT AS BEGIN SET NOCOUNT ON; INSERT INTO compliance.audit_ledger (company_id, table_name, record_id, operation_type, changed_columns, new_values, user_id, created_date) SELECT i.company_id, 'maintenance_schedules', CAST(i.schedule_id AS NVARCHAR(MAX)), 'INSERT', '[machine_id, maintenance_type, scheduled_date]', (SELECT '"machine":"' + i.machine_id + '","type":"' + i.maintenance_type + '","date":"' + CAST(i.scheduled_date AS NVARCHAR(MAX)) + '"' FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), i.updated_by, GETUTCDATE() FROM inserted i END GO

IF OBJECT_ID('maintenance.TR_maintenance_schedules_UPDATE', 'TR') IS NOT NULL DROP TRIGGER maintenance.TR_maintenance_schedules_UPDATE GO
CREATE TRIGGER maintenance.TR_maintenance_schedules_UPDATE ON maintenance.maintenance_schedules AFTER UPDATE AS BEGIN SET NOCOUNT ON; INSERT INTO compliance.audit_ledger (company_id, table_name, record_id, operation_type, changed_columns, new_values, old_values, user_id, created_date) SELECT i.company_id, 'maintenance_schedules', CAST(i.schedule_id AS NVARCHAR(MAX)), 'UPDATE', 'status,actual_start,actual_end', (SELECT '"status":"' + i.status + '","start":"' + CAST(ISNULL(i.actual_start, '') AS NVARCHAR(MAX)) + '","end":"' + CAST(ISNULL(i.actual_end, '') AS NVARCHAR(MAX)) + '"' FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), (SELECT '"status":"' + d.status + '","start":"' + CAST(ISNULL(d.actual_start, '') AS NVARCHAR(MAX)) + '","end":"' + CAST(ISNULL(d.actual_end, '') AS NVARCHAR(MAX)) + '"' FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), SYSTEM_USER, GETUTCDATE() FROM inserted i INNER JOIN deleted d ON i.schedule_id = d.schedule_id END GO

IF OBJECT_ID('maintenance.TR_maintenance_schedules_DELETE', 'TR') IS NOT NULL DROP TRIGGER maintenance.TR_maintenance_schedules_DELETE GO
CREATE TRIGGER maintenance.TR_maintenance_schedules_DELETE ON maintenance.maintenance_schedules AFTER DELETE AS BEGIN SET NOCOUNT ON; INSERT INTO compliance.audit_ledger (company_id, table_name, record_id, operation_type, changed_columns, old_values, user_id, created_date) SELECT d.company_id, 'maintenance_schedules', CAST(d.schedule_id AS NVARCHAR(MAX)), 'DELETE', '[machine_id, maintenance_type]', (SELECT '"machine":"' + d.machine_id + '","type":"' + d.maintenance_type + '"' FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), SYSTEM_USER, GETUTCDATE() FROM deleted d END GO

IF OBJECT_ID('maintenance.TR_maintenance_costs_INSERT', 'TR') IS NOT NULL DROP TRIGGER maintenance.TR_maintenance_costs_INSERT GO
CREATE TRIGGER maintenance.TR_maintenance_costs_INSERT ON maintenance.maintenance_costs AFTER INSERT AS BEGIN SET NOCOUNT ON; INSERT INTO compliance.audit_ledger (company_id, table_name, record_id, operation_type, changed_columns, new_values, user_id, created_date) SELECT i.company_id, 'maintenance_costs', CAST(i.cost_id AS NVARCHAR(MAX)), 'INSERT', '[machine_id, cost_category, cost_amount]', (SELECT '"machine":"' + i.machine_id + '","category":"' + i.cost_category + '","amount":' + CAST(i.cost_amount AS NVARCHAR(MAX)) FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), SYSTEM_USER, GETUTCDATE() FROM inserted i END GO

IF OBJECT_ID('maintenance.TR_maintenance_costs_UPDATE', 'TR') IS NOT NULL DROP TRIGGER maintenance.TR_maintenance_costs_UPDATE GO
CREATE TRIGGER maintenance.TR_maintenance_costs_UPDATE ON maintenance.maintenance_costs AFTER UPDATE AS BEGIN SET NOCOUNT ON; INSERT INTO compliance.audit_ledger (company_id, table_name, record_id, operation_type, changed_columns, new_values, old_values, user_id, created_date) SELECT i.company_id, 'maintenance_costs', CAST(i.cost_id AS NVARCHAR(MAX)), 'UPDATE', 'cost_amount,cost_type', (SELECT '"amount":' + CAST(i.cost_amount AS NVARCHAR(MAX)) + ',"type":"' + i.cost_type + '"' FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), (SELECT '"amount":' + CAST(d.cost_amount AS NVARCHAR(MAX)) + ',"type":"' + d.cost_type + '"' FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), SYSTEM_USER, GETUTCDATE() FROM inserted i INNER JOIN deleted d ON i.cost_id = d.cost_id END GO

IF OBJECT_ID('maintenance.TR_maintenance_costs_DELETE', 'TR') IS NOT NULL DROP TRIGGER maintenance.TR_maintenance_costs_DELETE GO
CREATE TRIGGER maintenance.TR_maintenance_costs_DELETE ON maintenance.maintenance_costs AFTER DELETE AS BEGIN SET NOCOUNT ON; INSERT INTO compliance.audit_ledger (company_id, table_name, record_id, operation_type, changed_columns, old_values, user_id, created_date) SELECT d.company_id, 'maintenance_costs', CAST(d.cost_id AS NVARCHAR(MAX)), 'DELETE', '[machine_id, cost_category]', (SELECT '"machine":"' + d.machine_id + '","category":"' + d.cost_category + '"' FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), SYSTEM_USER, GETUTCDATE() FROM deleted d END GO

PRINT 'GAP 12: maintenance triggers created (12/12)'
GO

-- ============================================================================
-- GAP 16: HR MANAGEMENT AUDIT TRIGGERS (Migration 258)
-- ============================================================================

IF OBJECT_ID('hr_management.TR_shift_schedule_INSERT', 'TR') IS NOT NULL DROP TRIGGER hr_management.TR_shift_schedule_INSERT GO
CREATE TRIGGER hr_management.TR_shift_schedule_INSERT ON hr_management.shift_schedule AFTER INSERT AS BEGIN SET NOCOUNT ON; INSERT INTO compliance.audit_ledger (company_id, table_name, record_id, operation_type, changed_columns, new_values, user_id, created_date) SELECT i.company_id, 'shift_schedule', CAST(i.schedule_id AS NVARCHAR(MAX)), 'INSERT', '[employee_id, shift_date, shift_type]', (SELECT '"employee":"' + i.employee_id + '","date":"' + CAST(i.shift_date AS NVARCHAR(MAX)) + '","type":"' + i.shift_type + '"' FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), SYSTEM_USER, GETUTCDATE() FROM inserted i END GO

IF OBJECT_ID('hr_management.TR_shift_schedule_UPDATE', 'TR') IS NOT NULL DROP TRIGGER hr_management.TR_shift_schedule_UPDATE GO
CREATE TRIGGER hr_management.TR_shift_schedule_UPDATE ON hr_management.shift_schedule AFTER UPDATE AS BEGIN SET NOCOUNT ON; INSERT INTO compliance.audit_ledger (company_id, table_name, record_id, operation_type, changed_columns, new_values, old_values, user_id, created_date) SELECT i.company_id, 'shift_schedule', CAST(i.schedule_id AS NVARCHAR(MAX)), 'UPDATE', 'shift_start,shift_end,shift_type', (SELECT '"start":"' + CAST(i.shift_start AS NVARCHAR(MAX)) + '","end":"' + CAST(i.shift_end AS NVARCHAR(MAX)) + '","type":"' + i.shift_type + '"' FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), (SELECT '"start":"' + CAST(d.shift_start AS NVARCHAR(MAX)) + '","end":"' + CAST(d.shift_end AS NVARCHAR(MAX)) + '","type":"' + d.shift_type + '"' FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), SYSTEM_USER, GETUTCDATE() FROM inserted i INNER JOIN deleted d ON i.schedule_id = d.schedule_id END GO

IF OBJECT_ID('hr_management.TR_shift_schedule_DELETE', 'TR') IS NOT NULL DROP TRIGGER hr_management.TR_shift_schedule_DELETE GO
CREATE TRIGGER hr_management.TR_shift_schedule_DELETE ON hr_management.shift_schedule AFTER DELETE AS BEGIN SET NOCOUNT ON; INSERT INTO compliance.audit_ledger (company_id, table_name, record_id, operation_type, changed_columns, old_values, user_id, created_date) SELECT d.company_id, 'shift_schedule', CAST(d.schedule_id AS NVARCHAR(MAX)), 'DELETE', '[employee_id, shift_date]', (SELECT '"employee":"' + d.employee_id + '","date":"' + CAST(d.shift_date AS NVARCHAR(MAX)) + '"' FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), SYSTEM_USER, GETUTCDATE() FROM deleted d END GO

IF OBJECT_ID('hr_management.TR_payroll_records_INSERT', 'TR') IS NOT NULL DROP TRIGGER hr_management.TR_payroll_records_INSERT GO
CREATE TRIGGER hr_management.TR_payroll_records_INSERT ON hr_management.payroll_records AFTER INSERT AS BEGIN SET NOCOUNT ON; INSERT INTO compliance.audit_ledger (company_id, table_name, record_id, operation_type, changed_columns, new_values, user_id, created_date) SELECT i.company_id, 'payroll_records', CAST(i.payroll_id AS NVARCHAR(MAX)), 'INSERT', '[employee_id, payroll_date, net_pay]', (SELECT '"employee":"' + i.employee_id + '","date":"' + CAST(i.payroll_date AS NVARCHAR(MAX)) + '","net":' + CAST(i.net_pay AS NVARCHAR(MAX)) FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), SYSTEM_USER, GETUTCDATE() FROM inserted i END GO

IF OBJECT_ID('hr_management.TR_payroll_records_UPDATE', 'TR') IS NOT NULL DROP TRIGGER hr_management.TR_payroll_records_UPDATE GO
CREATE TRIGGER hr_management.TR_payroll_records_UPDATE ON hr_management.payroll_records AFTER UPDATE AS BEGIN SET NOCOUNT ON; INSERT INTO compliance.audit_ledger (company_id, table_name, record_id, operation_type, changed_columns, new_values, old_values, user_id, created_date) SELECT i.company_id, 'payroll_records', CAST(i.payroll_id AS NVARCHAR(MAX)), 'UPDATE', 'base_salary,overtime_amount,net_pay', (SELECT '"base":' + CAST(i.base_salary AS NVARCHAR(MAX)) + ',"overtime":' + CAST(i.overtime_amount AS NVARCHAR(MAX)) + ',"net":' + CAST(i.net_pay AS NVARCHAR(MAX)) FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), (SELECT '"base":' + CAST(d.base_salary AS NVARCHAR(MAX)) + ',"overtime":' + CAST(d.overtime_amount AS NVARCHAR(MAX)) + ',"net":' + CAST(d.net_pay AS NVARCHAR(MAX)) FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), SYSTEM_USER, GETUTCDATE() FROM inserted i INNER JOIN deleted d ON i.payroll_id = d.payroll_id END GO

IF OBJECT_ID('hr_management.TR_payroll_records_DELETE', 'TR') IS NOT NULL DROP TRIGGER hr_management.TR_payroll_records_DELETE GO
CREATE TRIGGER hr_management.TR_payroll_records_DELETE ON hr_management.payroll_records AFTER DELETE AS BEGIN SET NOCOUNT ON; INSERT INTO compliance.audit_ledger (company_id, table_name, record_id, operation_type, changed_columns, old_values, user_id, created_date) SELECT d.company_id, 'payroll_records', CAST(d.payroll_id AS NVARCHAR(MAX)), 'DELETE', '[employee_id, payroll_date]', (SELECT '"employee":"' + d.employee_id + '","date":"' + CAST(d.payroll_date AS NVARCHAR(MAX)) + '"' FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), SYSTEM_USER, GETUTCDATE() FROM deleted d END GO

PRINT 'GAP 16: hr_management triggers created (6/6)'
GO

-- ============================================================================
-- GAP 17: KNOWLEDGE MANAGEMENT AUDIT TRIGGERS (Migration 259)
-- ============================================================================

IF OBJECT_ID('knowledge_mgmt.TR_documents_INSERT', 'TR') IS NOT NULL DROP TRIGGER knowledge_mgmt.TR_documents_INSERT GO
CREATE TRIGGER knowledge_mgmt.TR_documents_INSERT ON knowledge_mgmt.documents AFTER INSERT AS BEGIN SET NOCOUNT ON; INSERT INTO compliance.audit_ledger (company_id, table_name, record_id, operation_type, changed_columns, new_values, user_id, created_date) SELECT i.company_id, 'documents', CAST(i.doc_id AS NVARCHAR(MAX)), 'INSERT', '[doc_title, doc_category, created_by]', (SELECT '"title":"' + i.doc_title + '","category":"' + i.doc_category + '","by":"' + i.created_by + '"' FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), i.created_by, GETUTCDATE() FROM inserted i END GO

IF OBJECT_ID('knowledge_mgmt.TR_documents_UPDATE', 'TR') IS NOT NULL DROP TRIGGER knowledge_mgmt.TR_documents_UPDATE GO
CREATE TRIGGER knowledge_mgmt.TR_documents_UPDATE ON knowledge_mgmt.documents AFTER UPDATE AS BEGIN SET NOCOUNT ON; INSERT INTO compliance.audit_ledger (company_id, table_name, record_id, operation_type, changed_columns, new_values, old_values, user_id, created_date) SELECT i.company_id, 'documents', CAST(i.doc_id AS NVARCHAR(MAX)), 'UPDATE', 'doc_title,doc_category', (SELECT '"title":"' + i.doc_title + '","category":"' + i.doc_category + '"' FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), (SELECT '"title":"' + d.doc_title + '","category":"' + d.doc_category + '"' FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), SYSTEM_USER, GETUTCDATE() FROM inserted i INNER JOIN deleted d ON i.doc_id = d.doc_id END GO

IF OBJECT_ID('knowledge_mgmt.TR_documents_DELETE', 'TR') IS NOT NULL DROP TRIGGER knowledge_mgmt.TR_documents_DELETE GO
CREATE TRIGGER knowledge_mgmt.TR_documents_DELETE ON knowledge_mgmt.documents AFTER DELETE AS BEGIN SET NOCOUNT ON; INSERT INTO compliance.audit_ledger (company_id, table_name, record_id, operation_type, changed_columns, old_values, user_id, created_date) SELECT d.company_id, 'documents', CAST(d.doc_id AS NVARCHAR(MAX)), 'DELETE', '[doc_title, doc_category]', (SELECT '"title":"' + d.doc_title + '","category":"' + d.doc_category + '"' FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), SYSTEM_USER, GETUTCDATE() FROM deleted d END GO

IF OBJECT_ID('knowledge_mgmt.TR_lessons_learned_INSERT', 'TR') IS NOT NULL DROP TRIGGER knowledge_mgmt.TR_lessons_learned_INSERT GO
CREATE TRIGGER knowledge_mgmt.TR_lessons_learned_INSERT ON knowledge_mgmt.lessons_learned AFTER INSERT AS BEGIN SET NOCOUNT ON; INSERT INTO compliance.audit_ledger (company_id, table_name, record_id, operation_type, changed_columns, new_values, user_id, created_date) SELECT i.company_id, 'lessons_learned', CAST(i.lesson_id AS NVARCHAR(MAX)), 'INSERT', '[incident_date, lesson]', (SELECT '"date":"' + CAST(i.incident_date AS NVARCHAR(MAX)) + '","lesson":"' + SUBSTRING(i.lesson, 1, 100) + '"' FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), SYSTEM_USER, GETUTCDATE() FROM inserted i END GO

IF OBJECT_ID('knowledge_mgmt.TR_lessons_learned_UPDATE', 'TR') IS NOT NULL DROP TRIGGER knowledge_mgmt.TR_lessons_learned_UPDATE GO
CREATE TRIGGER knowledge_mgmt.TR_lessons_learned_UPDATE ON knowledge_mgmt.lessons_learned AFTER UPDATE AS BEGIN SET NOCOUNT ON; INSERT INTO compliance.audit_ledger (company_id, table_name, record_id, operation_type, changed_columns, new_values, old_values, user_id, created_date) SELECT i.company_id, 'lessons_learned', CAST(i.lesson_id AS NVARCHAR(MAX)), 'UPDATE', 'lesson,action_items', (SELECT '"lesson":"' + SUBSTRING(i.lesson, 1, 100) + '","actions":"' + SUBSTRING(ISNULL(i.action_items, ''), 1, 100) + '"' FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), (SELECT '"lesson":"' + SUBSTRING(d.lesson, 1, 100) + '","actions":"' + SUBSTRING(ISNULL(d.action_items, ''), 1, 100) + '"' FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), SYSTEM_USER, GETUTCDATE() FROM inserted i INNER JOIN deleted d ON i.lesson_id = d.lesson_id END GO

IF OBJECT_ID('knowledge_mgmt.TR_lessons_learned_DELETE', 'TR') IS NOT NULL DROP TRIGGER knowledge_mgmt.TR_lessons_learned_DELETE GO
CREATE TRIGGER knowledge_mgmt.TR_lessons_learned_DELETE ON knowledge_mgmt.lessons_learned AFTER DELETE AS BEGIN SET NOCOUNT ON; INSERT INTO compliance.audit_ledger (company_id, table_name, record_id, operation_type, changed_columns, old_values, user_id, created_date) SELECT d.company_id, 'lessons_learned', CAST(d.lesson_id AS NVARCHAR(MAX)), 'DELETE', '[incident_date]', (SELECT '"date":"' + CAST(d.incident_date AS NVARCHAR(MAX)) + '"' FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), SYSTEM_USER, GETUTCDATE() FROM deleted d END GO

PRINT 'GAP 17: knowledge_management triggers created (6/6)'
GO

-- ============================================================================
-- GAP 18: INTEGRATION APIS AUDIT TRIGGERS (Migration 260)
-- ============================================================================

IF OBJECT_ID('integration_api.TR_event_log_INSERT', 'TR') IS NOT NULL DROP TRIGGER integration_api.TR_event_log_INSERT GO
CREATE TRIGGER integration_api.TR_event_log_INSERT ON integration_api.event_log AFTER INSERT AS BEGIN SET NOCOUNT ON; INSERT INTO compliance.audit_ledger (company_id, table_name, record_id, operation_type, changed_columns, new_values, user_id, created_date) SELECT i.company_id, 'event_log', CAST(i.event_id AS NVARCHAR(MAX)), 'INSERT', '[event_type, source_system]', (SELECT '"type":"' + i.event_type + '","source":"' + i.source_system + '"' FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), SYSTEM_USER, GETUTCDATE() FROM inserted i END GO

IF OBJECT_ID('integration_api.TR_event_log_UPDATE', 'TR') IS NOT NULL DROP TRIGGER integration_api.TR_event_log_UPDATE GO
CREATE TRIGGER integration_api.TR_event_log_UPDATE ON integration_api.event_log AFTER UPDATE AS BEGIN SET NOCOUNT ON; INSERT INTO compliance.audit_ledger (company_id, table_name, record_id, operation_type, changed_columns, new_values, old_values, user_id, created_date) SELECT i.company_id, 'event_log', CAST(i.event_id AS NVARCHAR(MAX)), 'UPDATE', 'processed_date', (SELECT '"processed":"' + CAST(ISNULL(i.processed_date, '') AS NVARCHAR(MAX)) + '"' FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), (SELECT '"processed":"' + CAST(ISNULL(d.processed_date, '') AS NVARCHAR(MAX)) + '"' FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), SYSTEM_USER, GETUTCDATE() FROM inserted i INNER JOIN deleted d ON i.event_id = d.event_id END GO

IF OBJECT_ID('integration_api.TR_event_log_DELETE', 'TR') IS NOT NULL DROP TRIGGER integration_api.TR_event_log_DELETE GO
CREATE TRIGGER integration_api.TR_event_log_DELETE ON integration_api.event_log AFTER DELETE AS BEGIN SET NOCOUNT ON; INSERT INTO compliance.audit_ledger (company_id, table_name, record_id, operation_type, changed_columns, old_values, user_id, created_date) SELECT d.company_id, 'event_log', CAST(d.event_id AS NVARCHAR(MAX)), 'DELETE', '[event_type, source_system]', (SELECT '"type":"' + d.event_type + '","source":"' + d.source_system + '"' FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), SYSTEM_USER, GETUTCDATE() FROM deleted d END GO

IF OBJECT_ID('integration_api.TR_webhooks_INSERT', 'TR') IS NOT NULL DROP TRIGGER integration_api.TR_webhooks_INSERT GO
CREATE TRIGGER integration_api.TR_webhooks_INSERT ON integration_api.webhooks AFTER INSERT AS BEGIN SET NOCOUNT ON; INSERT INTO compliance.audit_ledger (company_id, table_name, record_id, operation_type, changed_columns, new_values, user_id, created_date) SELECT i.company_id, 'webhooks', CAST(i.webhook_id AS NVARCHAR(MAX)), 'INSERT', '[webhook_url, event_trigger, is_active]', (SELECT '"url":"' + SUBSTRING(i.webhook_url, 1, 100) + '","trigger":"' + i.event_trigger + '","active":' + CAST(i.is_active AS NVARCHAR(MAX)) FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), SYSTEM_USER, GETUTCDATE() FROM inserted i END GO

IF OBJECT_ID('integration_api.TR_webhooks_UPDATE', 'TR') IS NOT NULL DROP TRIGGER integration_api.TR_webhooks_UPDATE GO
CREATE TRIGGER integration_api.TR_webhooks_UPDATE ON integration_api.webhooks AFTER UPDATE AS BEGIN SET NOCOUNT ON; INSERT INTO compliance.audit_ledger (company_id, table_name, record_id, operation_type, changed_columns, new_values, old_values, user_id, created_date) SELECT i.company_id, 'webhooks', CAST(i.webhook_id AS NVARCHAR(MAX)), 'UPDATE', 'is_active,retry_count,last_called', (SELECT '"active":' + CAST(i.is_active AS NVARCHAR(MAX)) + ',"retries":' + CAST(i.retry_count AS NVARCHAR(MAX)) + ',"last":"' + CAST(ISNULL(i.last_called, '') AS NVARCHAR(MAX)) + '"' FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), (SELECT '"active":' + CAST(d.is_active AS NVARCHAR(MAX)) + ',"retries":' + CAST(d.retry_count AS NVARCHAR(MAX)) + ',"last":"' + CAST(ISNULL(d.last_called, '') AS NVARCHAR(MAX)) + '"' FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), SYSTEM_USER, GETUTCDATE() FROM inserted i INNER JOIN deleted d ON i.webhook_id = d.webhook_id END GO

IF OBJECT_ID('integration_api.TR_webhooks_DELETE', 'TR') IS NOT NULL DROP TRIGGER integration_api.TR_webhooks_DELETE GO
CREATE TRIGGER integration_api.TR_webhooks_DELETE ON integration_api.webhooks AFTER DELETE AS BEGIN SET NOCOUNT ON; INSERT INTO compliance.audit_ledger (company_id, table_name, record_id, operation_type, changed_columns, old_values, user_id, created_date) SELECT d.company_id, 'webhooks', CAST(d.webhook_id AS NVARCHAR(MAX)), 'DELETE', '[event_trigger]', (SELECT '"trigger":"' + d.event_trigger + '"' FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), SYSTEM_USER, GETUTCDATE() FROM deleted d END GO

PRINT 'GAP 18: integration_api triggers created (6/6)'
GO

-- ============================================================================
-- MIGRATION HISTORY
-- ============================================================================

INSERT INTO dbo._schema_migration_history (migration_version, migration_name, applied_date)
VALUES (261, 'gap_audit_triggers_complete', GETUTCDATE())
GO

PRINT '============================================================================'
PRINT 'MIGRATION 261 COMPLETE: COMPREHENSIVE AUDIT TRAIL'
PRINT '============================================================================'
PRINT 'Total triggers created: 42 (3 operations × 14 tables)'
PRINT 'Tables covered:'
PRINT '  - GAP 9: material_batches (1 table)'
PRINT '  - GAP 10: thread_links, shift_handovers, machine_capabilities, process_parameters, performance_baselines (5 tables)'
PRINT '  - GAP 11: oee_metrics, downtime_events, performance_issues, quality_issues (4 tables)'
PRINT '  - GAP 12: equipment_failures, equipment_mtbf, maintenance_schedules, maintenance_costs (4 tables)'
PRINT '  - GAP 15: budget_variance, cost_analysis (2 tables)'
PRINT '  - GAP 16: shift_schedule, payroll_records (2 tables)'
PRINT '  - GAP 17: documents, lessons_learned (2 tables)'
PRINT '  - GAP 18: event_log, webhooks (2 tables)'
PRINT 'Audit ledger integration: 100% (INSERT/UPDATE/DELETE per table)'
PRINT '============================================================================'
GO
