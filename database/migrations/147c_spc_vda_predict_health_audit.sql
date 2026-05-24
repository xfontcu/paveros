/* Migration 147c — SPC + VDA + Predictive + Health + Audit columns */
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;

-- BLOQUE D: SPC Western Electric Rules (corrected table/column names)
PRINT '[D] SPC Western Electric rules...';

IF OBJECT_ID('quality.v_spc_western_electric_violations', 'V') IS NOT NULL
    DROP VIEW quality.v_spc_western_electric_violations;
GO
CREATE VIEW quality.v_spc_western_electric_violations AS
WITH numbered AS (
    SELECT
        m.id, m.control_plan_char_id, m.measured_value, m.created_at,
        m.nominal_value AS nominal,
        m.upper_limit AS usl,
        m.lower_limit AS lsl,
        (m.upper_limit - m.lower_limit) / 6.0 AS sigma,
        m.nominal_value + (m.upper_limit - m.lower_limit) / 6.0 AS plus_1s,
        m.nominal_value - (m.upper_limit - m.lower_limit) / 6.0 AS minus_1s,
        m.nominal_value + 2.0 * (m.upper_limit - m.lower_limit) / 6.0 AS plus_2s,
        m.nominal_value - 2.0 * (m.upper_limit - m.lower_limit) / 6.0 AS minus_2s,
        ROW_NUMBER() OVER (PARTITION BY m.control_plan_char_id ORDER BY m.created_at DESC) AS rn,
        CASE WHEN m.measured_value > m.nominal_value THEN 1 ELSE -1 END AS side
    FROM quality.spc_measurements m
    WHERE m.upper_limit IS NOT NULL AND m.lower_limit IS NOT NULL
      AND m.nominal_value IS NOT NULL AND m.upper_limit > m.lower_limit
),
rules AS (
    SELECT n.control_plan_char_id, n.id AS measurement_id, n.created_at,
        -- Rule 1: Beyond 3σ (USL/LSL)
        CASE WHEN n.measured_value > n.usl OR n.measured_value < n.lsl THEN 1 ELSE 0 END AS rule1_beyond_3sigma,
        -- Rule 2: 9 consecutive same side of center
        CASE WHEN n.rn >= 9 AND (
            SELECT COUNT(DISTINCT n2.side) FROM numbered n2
            WHERE n2.control_plan_char_id = n.control_plan_char_id AND n2.rn BETWEEN n.rn - 8 AND n.rn
        ) = 1 THEN 1 ELSE 0 END AS rule2_9_same_side,
        -- Rule 5: 2 of 3 beyond 2σ
        CASE WHEN n.rn >= 3 AND (
            SELECT COUNT(*) FROM numbered n2
            WHERE n2.control_plan_char_id = n.control_plan_char_id AND n2.rn BETWEEN n.rn - 2 AND n.rn
              AND (n2.measured_value > n2.plus_2s OR n2.measured_value < n2.minus_2s)
        ) >= 2 THEN 1 ELSE 0 END AS rule5_2of3_beyond_2sigma,
        -- Rule 6: 4 of 5 beyond 1σ
        CASE WHEN n.rn >= 5 AND (
            SELECT COUNT(*) FROM numbered n2
            WHERE n2.control_plan_char_id = n.control_plan_char_id AND n2.rn BETWEEN n.rn - 4 AND n.rn
              AND (n2.measured_value > n2.plus_1s OR n2.measured_value < n2.minus_1s)
        ) >= 4 THEN 1 ELSE 0 END AS rule6_4of5_beyond_1sigma,
        -- Rule 7: 15 within 1σ (stratification)
        CASE WHEN n.rn >= 15 AND (
            SELECT COUNT(*) FROM numbered n2
            WHERE n2.control_plan_char_id = n.control_plan_char_id AND n2.rn BETWEEN n.rn - 14 AND n.rn
              AND n2.measured_value BETWEEN n2.minus_1s AND n2.plus_1s
        ) = 15 THEN 1 ELSE 0 END AS rule7_15_within_1sigma,
        -- Rule 8: 8 beyond 1σ both sides (mixture)
        CASE WHEN n.rn >= 8 AND (
            SELECT COUNT(*) FROM numbered n2
            WHERE n2.control_plan_char_id = n.control_plan_char_id AND n2.rn BETWEEN n.rn - 7 AND n.rn
              AND (n2.measured_value > n2.plus_1s OR n2.measured_value < n2.minus_1s)
        ) = 8 THEN 1 ELSE 0 END AS rule8_8_beyond_1sigma
    FROM numbered n WHERE n.rn <= 100
)
SELECT r.control_plan_char_id, r.measurement_id, r.created_at,
    r.rule1_beyond_3sigma, r.rule2_9_same_side,
    r.rule5_2of3_beyond_2sigma, r.rule6_4of5_beyond_1sigma,
    r.rule7_15_within_1sigma, r.rule8_8_beyond_1sigma,
    r.rule1_beyond_3sigma + r.rule2_9_same_side + r.rule5_2of3_beyond_2sigma +
    r.rule6_4of5_beyond_1sigma + r.rule7_15_within_1sigma + r.rule8_8_beyond_1sigma AS total_violations
FROM rules r
WHERE r.rule1_beyond_3sigma = 1 OR r.rule2_9_same_side = 1 OR r.rule5_2of3_beyond_2sigma = 1
   OR r.rule6_4of5_beyond_1sigma = 1 OR r.rule7_15_within_1sigma = 1 OR r.rule8_8_beyond_1sigma = 1;
GO

PRINT '[D] SPC OK';

-- BLOQUE E: VDA SP
PRINT '[E] VDA evidence...';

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

-- BLOQUE F: Predictive models
PRINT '[F] Predictive...';

IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name = 'predictive_models' AND schema_id = SCHEMA_ID('ai'))
CREATE TABLE ai.predictive_models (
    id UNIQUEIDENTIFIER DEFAULT NEWSEQUENTIALID() PRIMARY KEY,
    model_name VARCHAR(100) NOT NULL,
    model_type VARCHAR(50) NOT NULL CHECK (model_type IN ('die_wear','machine_failure','spare_consumption','quality_drift','oee_forecast')),
    target_entity_type VARCHAR(30) NULL,
    algorithm VARCHAR(50) NULL,
    training_data_from DATE NULL, training_data_to DATE NULL,
    training_samples INT NULL,
    accuracy_pct DECIMAL(5,2) NULL, precision_pct DECIMAL(5,2) NULL,
    recall_pct DECIMAL(5,2) NULL, f1_score DECIMAL(5,3) NULL,
    model_path VARCHAR(500) NULL, is_active BIT DEFAULT 1,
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
    predicted_value DECIMAL(18,4) NULL, predicted_date DATE NULL,
    confidence_pct DECIMAL(5,2) NULL,
    risk_level VARCHAR(20) NULL CHECK (risk_level IN ('low','medium','high','critical')),
    was_accurate BIT NULL, actual_value DECIMAL(18,4) NULL, actual_date DATE NULL,
    created_at DATETIME2 DEFAULT SYSDATETIME() NOT NULL,
    CONSTRAINT FK_predictions_model FOREIGN KEY (model_id) REFERENCES ai.predictive_models(id)
);

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_predictions_entity')
CREATE INDEX IX_predictions_entity ON ai.predictions(entity_type, entity_id, created_at DESC);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_predictions_model')
CREATE INDEX IX_predictions_model ON ai.predictions(model_id, created_at DESC);

PRINT '[F] Predictive OK';
GO

-- BLOQUE G: Health
PRINT '[G] Health...';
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

-- BLOQUE H: Audit columns
PRINT '[H] Audit columns...';
IF COL_LENGTH('financial.invoice_lines', 'created_at') IS NULL ALTER TABLE financial.invoice_lines ADD created_at DATETIME2 DEFAULT SYSDATETIME();
IF COL_LENGTH('financial.invoice_lines', 'modified_at') IS NULL ALTER TABLE financial.invoice_lines ADD modified_at DATETIME2 NULL;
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
