/* Migration 147b — Remaining blocks B-H (A completed) */
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;

-- BLOQUE B: Re-enable 11 disabled FKs (0 orphans verified)
PRINT '[B] Re-habilitando 11 FKs...';

ALTER TABLE dome_core.cupula_scopes WITH CHECK CHECK CONSTRAINT [FK__cupula_sc__paren__515009E6];
ALTER TABLE maintenance.work_orders WITH CHECK CHECK CONSTRAINT fk_work_orders_of;
ALTER TABLE maintenance.work_orders WITH CHECK CHECK CONSTRAINT fk_work_orders_company;
ALTER TABLE maintenance.work_orders WITH CHECK CHECK CONSTRAINT fk_work_orders_die;
ALTER TABLE maintenance.work_orders WITH CHECK CHECK CONSTRAINT fk_work_orders_assigned_to;
ALTER TABLE maintenance.work_orders WITH CHECK CHECK CONSTRAINT fk_wo_component_instance;
ALTER TABLE maintenance.work_orders WITH CHECK CHECK CONSTRAINT fk_wo_component_def;
ALTER TABLE maintenance.work_orders WITH CHECK CHECK CONSTRAINT fk_wo_normalized_component;
ALTER TABLE maintenance.work_orders WITH CHECK CHECK CONSTRAINT fk_wo_manufacturing_order;
ALTER TABLE maintenance.work_orders WITH CHECK CHECK CONSTRAINT fk_wo_department;
ALTER TABLE maintenance.work_orders WITH CHECK CHECK CONSTRAINT fk_wo_machine;

PRINT '[B] 11 FKs OK';
GO

-- BLOQUE C: AI tables
PRINT '[C] AI drift + metrics...';

IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name = 'few_shot_drift_log' AND schema_id = SCHEMA_ID('ai'))
CREATE TABLE ai.few_shot_drift_log (
    id UNIQUEIDENTIFIER DEFAULT NEWSEQUENTIALID() PRIMARY KEY,
    few_shot_id UNIQUEIDENTIFIER NOT NULL,
    drift_type VARCHAR(30) NOT NULL CHECK (drift_type IN ('schema_change','column_renamed','column_dropped','table_dropped','table_renamed','query_failure')),
    detected_at DATETIME2 DEFAULT SYSDATETIME() NOT NULL,
    old_reference NVARCHAR(500) NULL,
    new_reference NVARCHAR(500) NULL,
    auto_fixed BIT DEFAULT 0,
    fixed_at DATETIME2 NULL,
    fixed_by UNIQUEIDENTIFIER NULL,
    notes NVARCHAR(MAX) NULL,
    created_at DATETIME2 DEFAULT SYSDATETIME() NOT NULL
);

IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name = 'response_metrics' AND schema_id = SCHEMA_ID('ai'))
CREATE TABLE ai.response_metrics (
    id UNIQUEIDENTIFIER DEFAULT NEWSEQUENTIALID() PRIMARY KEY,
    conversation_id UNIQUEIDENTIFIER NULL,
    staff_id UNIQUEIDENTIFIER NULL,
    intent VARCHAR(50) NULL,
    model_used VARCHAR(50) NOT NULL,
    prompt_tokens INT NULL,
    completion_tokens INT NULL,
    latency_ms INT NULL,
    user_rating TINYINT NULL CHECK (user_rating BETWEEN 1 AND 5),
    user_feedback NVARCHAR(500) NULL,
    was_helpful BIT NULL,
    error_occurred BIT DEFAULT 0,
    error_type VARCHAR(100) NULL,
    created_at DATETIME2 DEFAULT SYSDATETIME() NOT NULL
);

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_drift_log_detected')
CREATE INDEX IX_drift_log_detected ON ai.few_shot_drift_log(detected_at DESC);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_response_metrics_created')
CREATE INDEX IX_response_metrics_created ON ai.response_metrics(created_at DESC);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_response_metrics_model')
CREATE INDEX IX_response_metrics_model ON ai.response_metrics(model_used, created_at DESC);

PRINT '[C] AI OK';
GO

-- BLOQUE D: SPC Western Electric Rules
PRINT '[D] SPC rules...';

IF OBJECT_ID('quality.v_spc_western_electric_violations', 'V') IS NOT NULL
    DROP VIEW quality.v_spc_western_electric_violations;
GO
CREATE VIEW quality.v_spc_western_electric_violations AS
WITH numbered AS (
    SELECT
        m.id, m.control_plan_char_id, m.measured_value, m.created_at,
        cp.nominal, cp.usl, cp.lsl,
        (cp.usl - cp.lsl) / 6.0 AS sigma,
        cp.nominal + (cp.usl - cp.lsl) / 6.0 AS plus_1s,
        cp.nominal - (cp.usl - cp.lsl) / 6.0 AS minus_1s,
        cp.nominal + 2 * (cp.usl - cp.lsl) / 6.0 AS plus_2s,
        cp.nominal - 2 * (cp.usl - cp.lsl) / 6.0 AS minus_2s,
        ROW_NUMBER() OVER (PARTITION BY m.control_plan_char_id ORDER BY m.created_at DESC) AS rn,
        CASE WHEN m.measured_value > cp.nominal THEN 1 ELSE -1 END AS side
    FROM quality.spc_measurements m
    JOIN quality.control_plan_chars cp ON cp.id = m.control_plan_char_id
    WHERE cp.usl IS NOT NULL AND cp.lsl IS NOT NULL AND cp.nominal IS NOT NULL
),
rules AS (
    SELECT n.control_plan_char_id, n.id AS measurement_id, n.created_at,
        CASE WHEN n.measured_value > n.usl OR n.measured_value < n.lsl THEN 1 ELSE 0 END AS rule1_beyond_3sigma,
        CASE WHEN n.rn >= 9 AND (
            SELECT COUNT(DISTINCT n2.side) FROM numbered n2
            WHERE n2.control_plan_char_id = n.control_plan_char_id AND n2.rn BETWEEN n.rn - 8 AND n.rn
        ) = 1 THEN 1 ELSE 0 END AS rule2_9_same_side,
        0 AS rule3_6_trending,
        0 AS rule4_14_alternating,
        CASE WHEN n.rn >= 3 AND (
            SELECT COUNT(*) FROM numbered n2
            WHERE n2.control_plan_char_id = n.control_plan_char_id AND n2.rn BETWEEN n.rn - 2 AND n.rn
              AND (n2.measured_value > n2.plus_2s OR n2.measured_value < n2.minus_2s)
        ) >= 2 THEN 1 ELSE 0 END AS rule5_2of3_beyond_2sigma,
        CASE WHEN n.rn >= 5 AND (
            SELECT COUNT(*) FROM numbered n2
            WHERE n2.control_plan_char_id = n.control_plan_char_id AND n2.rn BETWEEN n.rn - 4 AND n.rn
              AND (n2.measured_value > n2.plus_1s OR n2.measured_value < n2.minus_1s)
        ) >= 4 THEN 1 ELSE 0 END AS rule6_4of5_beyond_1sigma,
        CASE WHEN n.rn >= 15 AND (
            SELECT COUNT(*) FROM numbered n2
            WHERE n2.control_plan_char_id = n.control_plan_char_id AND n2.rn BETWEEN n.rn - 14 AND n.rn
              AND n2.measured_value BETWEEN n2.minus_1s AND n2.plus_1s
        ) = 15 THEN 1 ELSE 0 END AS rule7_15_within_1sigma,
        CASE WHEN n.rn >= 8 AND (
            SELECT COUNT(*) FROM numbered n2
            WHERE n2.control_plan_char_id = n.control_plan_char_id AND n2.rn BETWEEN n.rn - 7 AND n.rn
              AND (n2.measured_value > n2.plus_1s OR n2.measured_value < n2.minus_1s)
        ) = 8 THEN 1 ELSE 0 END AS rule8_8_beyond_1sigma
    FROM numbered n WHERE n.rn <= 100
)
SELECT r.control_plan_char_id, r.measurement_id, r.created_at,
    r.rule1_beyond_3sigma, r.rule2_9_same_side, r.rule3_6_trending, r.rule4_14_alternating,
    r.rule5_2of3_beyond_2sigma, r.rule6_4of5_beyond_1sigma, r.rule7_15_within_1sigma, r.rule8_8_beyond_1sigma,
    r.rule1_beyond_3sigma + r.rule2_9_same_side + r.rule5_2of3_beyond_2sigma +
    r.rule6_4of5_beyond_1sigma + r.rule7_15_within_1sigma + r.rule8_8_beyond_1sigma AS total_violations
FROM rules r
WHERE r.rule1_beyond_3sigma = 1 OR r.rule2_9_same_side = 1 OR r.rule5_2of3_beyond_2sigma = 1
   OR r.rule6_4of5_beyond_1sigma = 1 OR r.rule7_15_within_1sigma = 1 OR r.rule8_8_beyond_1sigma = 1;
GO

PRINT '[D] SPC OK';

-- BLOQUE E: VDA SP
PRINT '[E] VDA evidence SP...';

IF OBJECT_ID('quality.sp_generate_vda_evidence', 'P') IS NOT NULL
    DROP PROCEDURE quality.sp_generate_vda_evidence;
GO
CREATE PROCEDURE quality.sp_generate_vda_evidence
    @company_id INT = 20, @audit_date DATE = NULL
AS BEGIN
    SET NOCOUNT ON;
    SET @audit_date = ISNULL(@audit_date, CAST(SYSDATETIME() AS DATE));
    SELECT 'P2' AS vda_element, 'Project Management' AS description, COUNT(*) AS evidence_count FROM production.production_orders WHERE company_id = @company_id AND is_active = 1;
    SELECT 'P3' AS vda_element, 'Product/Process Development' AS description, COUNT(*) AS evidence_count FROM engineering.dies WHERE is_active = 1;
    SELECT 'P4' AS vda_element, 'Supplier Management' AS description, COUNT(*) AS evidence_count FROM master.suppliers WHERE is_active = 1 AND is_approved = 1;
    SELECT 'P5.1' AS vda_element, 'Process Control' AS description, COUNT(*) AS evidence_count FROM quality.control_plans WHERE is_active = 1;
    SELECT 'P5.2' AS vda_element, 'Traceability' AS description, COUNT(*) AS evidence_count FROM quality.lot_certificates WHERE is_active = 1;
    SELECT 'P5.4' AS vda_element, 'Equipment' AS description, COUNT(*) AS evidence_count FROM master.machines WHERE is_active = 1;
    SELECT 'P5.5' AS vda_element, 'OEE' AS description, COUNT(*) AS evidence_count FROM telemetry.oee_shifts WHERE shift_date >= DATEADD(MONTH, -6, @audit_date);
    SELECT 'P6.1' AS vda_element, 'NCR' AS description, COUNT(*) AS evidence_count FROM quality.nonconformity_reports WHERE is_active = 1;
    SELECT 'P6.2' AS vda_element, '8D' AS description, COUNT(*) AS evidence_count FROM quality.eight_d_reports WHERE is_active = 1;
    SELECT 'P6.4' AS vda_element, 'MSA' AS description, COUNT(*) AS evidence_count FROM quality.msa_studies WHERE is_active = 1;
    SELECT 'P7' AS vda_element, 'Customer Satisfaction' AS description, COUNT(*) AS evidence_count FROM rrhh.pgo_customer_satisfaction;
    SELECT 'P5.3' AS vda_element, 'ILUO' AS description, COUNT(*) AS evidence_count FROM rrhh.iluo_qualifications WHERE is_active = 1;
    SELECT 'P3.PPAP' AS vda_element, 'PPAP' AS description, COUNT(*) AS evidence_count FROM quality.ppap_submissions WHERE is_active = 1;
END;
GO

PRINT '[E] VDA OK';

-- BLOQUE F: Predictive Maintenance tables
PRINT '[F] Predictive models...';

IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name = 'predictive_models' AND schema_id = SCHEMA_ID('ai'))
CREATE TABLE ai.predictive_models (
    id UNIQUEIDENTIFIER DEFAULT NEWSEQUENTIALID() PRIMARY KEY,
    model_name VARCHAR(100) NOT NULL,
    model_type VARCHAR(50) NOT NULL CHECK (model_type IN ('die_wear','machine_failure','spare_consumption','quality_drift','oee_forecast')),
    target_entity_type VARCHAR(30) NULL,
    algorithm VARCHAR(50) NULL,
    training_data_from DATE NULL,
    training_data_to DATE NULL,
    training_samples INT NULL,
    accuracy_pct DECIMAL(5,2) NULL,
    precision_pct DECIMAL(5,2) NULL,
    recall_pct DECIMAL(5,2) NULL,
    f1_score DECIMAL(5,3) NULL,
    model_path VARCHAR(500) NULL,
    is_active BIT DEFAULT 1,
    trained_by UNIQUEIDENTIFIER NULL,
    created_at DATETIME2 DEFAULT SYSDATETIME() NOT NULL,
    notes NVARCHAR(MAX) NULL
);

IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name = 'predictions' AND schema_id = SCHEMA_ID('ai'))
CREATE TABLE ai.predictions (
    id UNIQUEIDENTIFIER DEFAULT NEWSEQUENTIALID() PRIMARY KEY,
    model_id UNIQUEIDENTIFIER NOT NULL,
    entity_type VARCHAR(30) NOT NULL,
    entity_id UNIQUEIDENTIFIER NOT NULL,
    prediction_type VARCHAR(50) NOT NULL,
    predicted_value DECIMAL(18,4) NULL,
    predicted_date DATE NULL,
    confidence_pct DECIMAL(5,2) NULL,
    risk_level VARCHAR(20) NULL CHECK (risk_level IN ('low','medium','high','critical')),
    was_accurate BIT NULL,
    actual_value DECIMAL(18,4) NULL,
    actual_date DATE NULL,
    created_at DATETIME2 DEFAULT SYSDATETIME() NOT NULL,
    CONSTRAINT FK_predictions_model FOREIGN KEY (model_id) REFERENCES ai.predictive_models(id)
);

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_predictions_entity')
CREATE INDEX IX_predictions_entity ON ai.predictions(entity_type, entity_id, created_at DESC);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_predictions_model')
CREATE INDEX IX_predictions_model ON ai.predictions(model_id, created_at DESC);

PRINT '[F] Predictive OK';
GO

-- BLOQUE G: Health check view
PRINT '[G] Health vista...';

IF OBJECT_ID('dbo.v_system_health', 'V') IS NOT NULL DROP VIEW dbo.v_system_health;
GO
CREATE VIEW dbo.v_system_health AS
SELECT
    (SELECT COUNT(*) FROM sys.tables WHERE type = 'U') AS total_tables,
    (SELECT COUNT(*) FROM sys.views) AS total_views,
    (SELECT COUNT(*) FROM sys.procedures) AS total_sps,
    (SELECT COUNT(*) FROM sys.triggers WHERE parent_class = 1) AS total_triggers,
    (SELECT SUM(p.rows) FROM sys.partitions p JOIN sys.tables t ON p.object_id = t.object_id WHERE p.index_id IN (0,1)) AS total_rows,
    (SELECT COUNT(*) FROM sys.foreign_keys WHERE is_disabled = 1) AS disabled_fks,
    (SELECT COUNT(*) FROM sys.indexes WHERE is_disabled = 1) AS disabled_indexes,
    (SELECT CAST(SUM(a.total_pages) * 8.0 / 1024 AS DECIMAL(10,2)) FROM sys.allocation_units a) AS db_size_mb,
    (SELECT COUNT(*) FROM nexus.event_bus WHERE status = 'pending') AS pending_events,
    (SELECT COUNT(*) FROM nexus.inbox WHERE is_read = 0) AS unread_inbox,
    SYSDATETIME() AS checked_at;
GO

PRINT '[G] Health OK';

-- BLOQUE H: Add created_at/modified_at
PRINT '[H] Audit columns...';

IF COL_LENGTH('financial.invoice_lines', 'created_at') IS NULL ALTER TABLE financial.invoice_lines ADD created_at DATETIME2 DEFAULT SYSDATETIME();
IF COL_LENGTH('financial.invoice_lines', 'modified_at') IS NULL ALTER TABLE financial.invoice_lines ADD modified_at DATETIME2 NULL;
IF COL_LENGTH('financial.payments', 'created_at') IS NULL ALTER TABLE financial.payments ADD created_at DATETIME2 DEFAULT SYSDATETIME();
IF COL_LENGTH('financial.payments', 'modified_at') IS NULL ALTER TABLE financial.payments ADD modified_at DATETIME2 NULL;
IF COL_LENGTH('supply.supplier_materials', 'modified_at') IS NULL ALTER TABLE supply.supplier_materials ADD modified_at DATETIME2 NULL;
IF COL_LENGTH('supply.supply_risk_events', 'modified_at') IS NULL ALTER TABLE supply.supply_risk_events ADD modified_at DATETIME2 NULL;
IF COL_LENGTH('docvault.document_links', 'created_at') IS NULL ALTER TABLE docvault.document_links ADD created_at DATETIME2 DEFAULT SYSDATETIME();
IF COL_LENGTH('docvault.document_tags', 'created_at') IS NULL ALTER TABLE docvault.document_tags ADD created_at DATETIME2 DEFAULT SYSDATETIME();
IF COL_LENGTH('docvault.document_versions', 'created_at') IS NULL ALTER TABLE docvault.document_versions ADD created_at DATETIME2 DEFAULT SYSDATETIME();
IF COL_LENGTH('nexus.inbox', 'modified_at') IS NULL ALTER TABLE nexus.inbox ADD modified_at DATETIME2 NULL;
IF COL_LENGTH('procurement.purchase_order_drafts', 'modified_at') IS NULL ALTER TABLE procurement.purchase_order_drafts ADD modified_at DATETIME2 NULL;

PRINT '[H] Audit columns OK';
PRINT '=== Migration 147 COMPLETADA ===';
GO
