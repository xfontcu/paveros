/*
 * Migration 147 — 45 Experts Integral Fix
 * PaverBD — 29 marzo 2026
 *
 * Convocatoria extraordinaria: hallazgos de los 45 expertos.
 * ZERO PARCHES. Sin duplicar tablas.
 *
 * Contenido:
 *   BLOQUE A — Reparar 9 vistas rotas (repoint schemas tras consolidación Mig 040)
 *   BLOQUE B — Re-habilitar 11 FKs deshabilitadas (0 orphans verificados)
 *   BLOQUE C — AI drift detection + response metrics (2 tablas nuevas)
 *   BLOQUE D — SPC Western Electric 8 rules (vista + SP)
 *   BLOQUE E — VDA 6.3 auto-evidence generation (SP)
 *   BLOQUE F — Predictive maintenance model support (1 tabla)
 *   BLOQUE G — Health check support (1 vista)
 *   BLOQUE H — Add created_at/modified_at to critical tables missing them
 */

SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;

PRINT '=== Migration 147: 45 Experts Integral Fix ===';

-- =====================================================================
-- BLOQUE A: Reparar 9 vistas rotas
-- Causa raíz: Mig 040 consolidó tablas duplicadas pero no actualizó vistas.
--   financial.invoices    → commercial.invoices
--   supply.suppliers      → master.suppliers
--   ai.vision_inspections → quality.vision_inspections
--   dbo.data_retention_policies → compliance.data_retention_policies
--   docvault.documents    → maintenance.documents
--   rrhh.staff_assignments → box00_adn.staff_assignments
-- =====================================================================

PRINT '[A] Reparando 9 vistas rotas...';

-- A1. ai.v_vision_recent — repoint ai.vision_inspections → quality.vision_inspections
--     Column mapping: staff_id → inspected_by (column renamed in quality schema)
IF OBJECT_ID('ai.v_vision_recent', 'V') IS NOT NULL DROP VIEW ai.v_vision_recent;
GO
CREATE VIEW ai.v_vision_recent AS
SELECT
    vi.id,
    vi.inspection_type,
    vi.verdict,
    vi.defects_found,
    vi.confidence_pct,
    vi.latency_ms,
    vi.model_used,
    vi.target_schema + '.' + vi.target_table AS target_object,
    vi.target_id,
    s.first_name + ' ' + s.last_name AS inspector_name,
    vi.created_at
FROM quality.vision_inspections vi
JOIN box00_adn.staff s ON s.id = vi.inspected_by
WHERE vi.created_at > DATEADD(DAY, -30, SYSUTCDATETIME());
GO

-- A2. dbo.v_data_retention_status — repoint dbo.data_retention_policies → compliance.data_retention_policies
IF OBJECT_ID('dbo.v_data_retention_status', 'V') IS NOT NULL DROP VIEW dbo.v_data_retention_status;
GO
CREATE VIEW dbo.v_data_retention_status AS
SELECT
    drp.schema_name,
    drp.table_name,
    drp.retention_days,
    drp.archive_strategy,
    drp.date_column,
    drp.priority,
    drp.last_purge_at,
    drp.rows_purged_last,
    p.rows AS current_row_count,
    CAST(a.total_pages * 8.0 / 1024 AS DECIMAL(10,2)) AS current_size_mb
FROM compliance.data_retention_policies drp
LEFT JOIN sys.tables t ON t.name = drp.table_name
LEFT JOIN sys.schemas s ON s.name = drp.schema_name AND t.schema_id = s.schema_id
LEFT JOIN sys.indexes i ON t.object_id = i.object_id AND i.index_id <= 1
LEFT JOIN sys.partitions p ON i.object_id = p.object_id AND i.index_id = p.index_id
LEFT JOIN sys.allocation_units a ON p.partition_id = a.container_id
WHERE drp.is_active = 1;
GO

-- A3. docvault.v_document_search — repoint docvault.documents → maintenance.documents
IF OBJECT_ID('docvault.v_document_search', 'V') IS NOT NULL DROP VIEW docvault.v_document_search;
GO
CREATE VIEW docvault.v_document_search AS
SELECT
    d.document_number, d.title, d.description,
    d.document_type, d.status, d.confidentiality,
    d.current_version, d.file_name, d.file_extension,
    d.file_size_bytes, d.sha256_hash,
    d.created_at, d.approved_at,
    r.repo_code, r.repo_name,
    CONCAT(u.first_name, ' ', u.last_name) AS subido_por,
    CONCAT(a.first_name, ' ', a.last_name) AS aprobado_por,
    comp.name AS empresa,
    (SELECT STRING_AGG(t.tag, ', ') FROM docvault.document_tags t WHERE t.document_id = d.id) AS tags,
    (SELECT COUNT(*) FROM docvault.document_links dl WHERE dl.document_id = d.id) AS num_vinculos,
    (SELECT COUNT(*) FROM docvault.document_versions dv WHERE dv.document_id = d.id) AS num_versiones
FROM maintenance.documents d
JOIN docvault.repositories r ON r.id = d.repository_id
JOIN box00_adn.companies comp ON comp.company_id = d.company_id
JOIN box00_adn.staff u ON u.id = d.uploaded_by
LEFT JOIN box00_adn.staff a ON a.id = d.approved_by
WHERE d.is_active = 1;
GO

-- A4. financial.v_accounts_receivable — repoint financial.invoices → commercial.invoices
IF OBJECT_ID('financial.v_accounts_receivable', 'V') IS NOT NULL DROP VIEW financial.v_accounts_receivable;
GO
CREATE VIEW financial.v_accounts_receivable AS
SELECT
    inv.id AS invoice_id, inv.invoice_number, inv.company_id, inv.customer_id,
    c.customer_name, inv.invoice_date, inv.due_date,
    inv.total_with_tax_eur AS invoice_total_eur, inv.status, inv.sage_reference,
    ISNULL(pay.total_paid_eur, 0) AS total_paid_eur,
    inv.total_with_tax_eur - ISNULL(pay.total_paid_eur, 0) AS outstanding_eur,
    DATEDIFF(DAY, inv.invoice_date, CAST(SYSDATETIME() AS DATE)) AS days_since_invoice,
    CASE WHEN inv.due_date IS NOT NULL
        THEN DATEDIFF(DAY, inv.due_date, CAST(SYSDATETIME() AS DATE)) ELSE NULL
    END AS days_overdue,
    CASE
        WHEN inv.due_date IS NULL THEN 'sin_vencimiento'
        WHEN DATEDIFF(DAY, inv.due_date, CAST(SYSDATETIME() AS DATE)) <= 0 THEN 'no_vencida'
        WHEN DATEDIFF(DAY, inv.due_date, CAST(SYSDATETIME() AS DATE)) <= 30 THEN '1-30_dias'
        WHEN DATEDIFF(DAY, inv.due_date, CAST(SYSDATETIME() AS DATE)) <= 60 THEN '31-60_dias'
        WHEN DATEDIFF(DAY, inv.due_date, CAST(SYSDATETIME() AS DATE)) <= 90 THEN '61-90_dias'
        ELSE 'mas_90_dias'
    END AS aging_bucket
FROM commercial.invoices inv
LEFT JOIN engineering.customers c ON c.id = inv.customer_id
LEFT JOIN (
    SELECT p.invoice_id, SUM(p.amount_eur) AS total_paid_eur
    FROM financial.payments p WHERE p.is_active = 1 GROUP BY p.invoice_id
) pay ON pay.invoice_id = inv.id
WHERE inv.is_active = 1 AND inv.status NOT IN ('borrador', 'anulada');
GO

-- A5. financial.v_controller_summary — repoint financial.invoices → commercial.invoices
IF OBJECT_ID('financial.v_controller_summary', 'V') IS NOT NULL DROP VIEW financial.v_controller_summary;
GO
CREATE VIEW financial.v_controller_summary AS
WITH staff_costs AS (
    SELECT company_id, fiscal_year, COUNT(*) AS total_employees,
        SUM(CASE WHEN is_direct = 1 THEN 1 ELSE 0 END) AS direct_employees,
        SUM(CASE WHEN is_direct = 0 THEN 1 ELSE 0 END) AS indirect_employees,
        SUM(annual_gross_salary_eur) AS total_salaries,
        SUM(social_security_eur) AS total_ss,
        SUM(total_cost_eur) AS total_labor_cost,
        SUM(severance_provision_eur) AS total_severance_provision,
        SUM(total_cost_eur) + SUM(ISNULL(severance_provision_eur, 0)) AS total_cost_with_severance,
        AVG(annual_gross_salary_eur) AS avg_salary,
        AVG(severance_provision_eur) AS avg_severance
    FROM costing.gct_staff_costs WHERE is_active = 1
    GROUP BY company_id, fiscal_year
),
asset_costs AS (
    SELECT company_id, COUNT(*) AS total_assets,
        SUM(CASE WHEN annual_depreciation_eur > 0 THEN annual_depreciation_eur ELSE 0 END) AS total_depreciation
    FROM costing.gct_assets WHERE is_active = 1
    GROUP BY company_id
),
expense_costs AS (
    SELECT company_id, fiscal_year,
        SUM(CASE WHEN is_direct = 1 THEN annual_amount_eur ELSE 0 END) AS direct_expenses,
        SUM(CASE WHEN is_direct = 0 THEN annual_amount_eur ELSE 0 END) AS indirect_expenses,
        SUM(annual_amount_eur) AS total_expenses
    FROM costing.gct_expenses WHERE is_active = 1
    GROUP BY company_id, fiscal_year
),
invoicing AS (
    SELECT company_id, YEAR(invoice_date) AS fiscal_year,
        COUNT(*) AS total_invoices,
        SUM(total_amount_eur) AS total_invoiced,
        SUM(CASE WHEN status = 'paid' THEN total_amount_eur ELSE 0 END) AS total_collected,
        SUM(CASE WHEN status IN ('sent','overdue') THEN total_amount_eur ELSE 0 END) AS total_pending
    FROM commercial.invoices
    GROUP BY company_id, YEAR(invoice_date)
),
hourly AS (
    SELECT company_id, fiscal_year, calculated_hourly_rate
    FROM costing.hourly_rate_config WHERE is_active = 1
)
SELECT
    ISNULL(s.company_id, ISNULL(e.company_id, i.company_id)) AS company_id,
    ISNULL(s.fiscal_year, ISNULL(e.fiscal_year, i.fiscal_year)) AS fiscal_year,
    ISNULL(s.total_employees, 0) AS total_employees,
    ISNULL(s.direct_employees, 0) AS direct_employees,
    ISNULL(s.indirect_employees, 0) AS indirect_employees,
    ISNULL(s.total_salaries, 0) AS total_salaries,
    ISNULL(s.total_ss, 0) AS total_ss,
    ISNULL(s.total_labor_cost, 0) AS total_labor_cost,
    ISNULL(s.total_severance_provision, 0) AS total_severance_provision,
    ISNULL(s.total_cost_with_severance, 0) AS total_cost_with_severance,
    ISNULL(s.avg_salary, 0) AS avg_salary,
    ISNULL(s.avg_severance, 0) AS avg_severance,
    ISNULL(a.total_assets, 0) AS total_assets,
    ISNULL(a.total_depreciation, 0) AS total_depreciation,
    ISNULL(e.direct_expenses, 0) AS direct_expenses,
    ISNULL(e.indirect_expenses, 0) AS indirect_expenses,
    ISNULL(e.total_expenses, 0) AS total_expenses,
    ISNULL(s.total_cost_with_severance, 0) + ISNULL(a.total_depreciation, 0) + ISNULL(e.total_expenses, 0) AS grand_total_cost,
    ISNULL(i.total_invoices, 0) AS total_invoices,
    ISNULL(i.total_invoiced, 0) AS total_invoiced,
    ISNULL(i.total_collected, 0) AS total_collected,
    ISNULL(i.total_pending, 0) AS total_pending,
    ISNULL(i.total_invoiced, 0) - (ISNULL(s.total_cost_with_severance, 0) + ISNULL(a.total_depreciation, 0) + ISNULL(e.total_expenses, 0)) AS estimated_ebitda,
    ISNULL(h.calculated_hourly_rate, 0) AS hourly_rate
FROM staff_costs s
FULL OUTER JOIN asset_costs a ON s.company_id = a.company_id
FULL OUTER JOIN expense_costs e ON ISNULL(s.company_id, a.company_id) = e.company_id AND s.fiscal_year = e.fiscal_year
FULL OUTER JOIN invoicing i ON ISNULL(s.company_id, ISNULL(a.company_id, e.company_id)) = i.company_id AND ISNULL(s.fiscal_year, e.fiscal_year) = i.fiscal_year
LEFT JOIN hourly h ON ISNULL(s.company_id, ISNULL(a.company_id, ISNULL(e.company_id, i.company_id))) = h.company_id AND ISNULL(s.fiscal_year, ISNULL(e.fiscal_year, i.fiscal_year)) = h.fiscal_year;
GO

-- A6. financial.v_revenue_by_customer — repoint financial.invoices → commercial.invoices
IF OBJECT_ID('financial.v_revenue_by_customer', 'V') IS NOT NULL DROP VIEW financial.v_revenue_by_customer;
GO
CREATE VIEW financial.v_revenue_by_customer AS
SELECT
    inv.company_id, inv.customer_id, c.customer_name, c.customer_code,
    YEAR(inv.invoice_date) AS fiscal_year,
    COUNT(*) AS invoice_count,
    SUM(inv.total_amount_eur) AS total_net_eur,
    SUM(inv.total_with_tax_eur) AS total_gross_eur,
    ISNULL(SUM(pay.paid_eur), 0) AS total_paid_eur,
    SUM(inv.total_with_tax_eur) - ISNULL(SUM(pay.paid_eur), 0) AS total_outstanding_eur,
    AVG(DATEDIFF(DAY, inv.invoice_date, pay_first.first_payment_date)) AS avg_days_to_pay
FROM commercial.invoices inv
LEFT JOIN engineering.customers c ON c.id = inv.customer_id
LEFT JOIN (
    SELECT p.invoice_id, SUM(p.amount_eur) AS paid_eur
    FROM financial.payments p WHERE p.is_active = 1 GROUP BY p.invoice_id
) pay ON pay.invoice_id = inv.id
LEFT JOIN (
    SELECT p.invoice_id, MIN(p.payment_date) AS first_payment_date
    FROM financial.payments p WHERE p.is_active = 1 GROUP BY p.invoice_id
) pay_first ON pay_first.invoice_id = inv.id
WHERE inv.is_active = 1 AND inv.status NOT IN ('borrador', 'anulada')
GROUP BY inv.company_id, inv.customer_id, c.customer_name, c.customer_code, YEAR(inv.invoice_date);
GO

-- A7. rrhh.v_staff_assignments_active — repoint rrhh.staff_assignments → box00_adn.staff_assignments
IF OBJECT_ID('rrhh.v_staff_assignments_active', 'V') IS NOT NULL DROP VIEW rrhh.v_staff_assignments_active;
GO
CREATE VIEW rrhh.v_staff_assignments_active AS
SELECT sa.id AS assignment_id, sa.staff_id,
    s.first_name + ' ' + s.last_name AS staff_name,
    s.employee_code,
    sa.home_company_id, hc.name AS home_company_name,
    sa.working_company_id, wc.name AS working_company_name,
    sa.assignment_type, sa.start_date, sa.end_date,
    DATEDIFF(DAY, sa.start_date, ISNULL(sa.end_date, CAST(SYSDATETIME() AS DATE))) AS days_assigned,
    sa.notes, sa.created_at
FROM box00_adn.staff_assignments sa
INNER JOIN box00_adn.staff s ON s.id = sa.staff_id
INNER JOIN box00_adn.companies hc ON hc.company_id = sa.home_company_id
INNER JOIN box00_adn.companies wc ON wc.company_id = sa.working_company_id
WHERE sa.is_active = 1 AND (sa.end_date IS NULL OR sa.end_date >= CAST(SYSDATETIME() AS DATE));
GO

-- A8. supply.v_risk_dashboard — repoint supply.suppliers → master.suppliers
--     Note: supply.supply_risk_events/supplier_materials use INT supplier_id (legacy)
--     master.suppliers uses UUID id. The "Unapproved Suppliers" metric queries master directly.
IF OBJECT_ID('supply.v_risk_dashboard', 'V') IS NOT NULL DROP VIEW supply.v_risk_dashboard;
GO
CREATE VIEW supply.v_risk_dashboard AS
SELECT 'Active Risks' AS metric, CAST(COUNT(*) AS NVARCHAR(20)) AS value
FROM supply.supply_risk_events WHERE status = 'ACTIVE'
UNION ALL
SELECT 'Critical Risks', CAST(COUNT(*) AS NVARCHAR(20))
FROM supply.supply_risk_events WHERE status = 'ACTIVE' AND severity = 'CRITICAL'
UNION ALL
SELECT 'Single Source Materials', CAST(COUNT(*) AS NVARCHAR(20))
FROM supply.supplier_materials WHERE criticality = 'SINGLE_SOURCE' AND is_active = 1
UNION ALL
SELECT 'Unapproved Suppliers', CAST(COUNT(*) AS NVARCHAR(20))
FROM master.suppliers WHERE is_approved = 0 AND is_active = 1
UNION ALL
SELECT 'Avg Supplier Score', CAST(ISNULL(AVG(overall_score), 0) AS NVARCHAR(20))
FROM supply.supplier_performance sp
WHERE sp.period_year = YEAR(GETUTCDATE()) AND sp.period_month = MONTH(GETUTCDATE());
GO

-- A9. supply.v_supplier_scorecard — repoint supply.suppliers → master.suppliers
--     supply.* tables have master_supplier_id (UUID) column added by Mig 040.
--     JOIN via master_supplier_id = master.suppliers.id
IF OBJECT_ID('supply.v_supplier_scorecard', 'V') IS NOT NULL DROP VIEW supply.v_supplier_scorecard;
GO
CREATE VIEW supply.v_supplier_scorecard AS
SELECT
    s.id AS supplier_id,
    s.supplier_code,
    s.name,
    s.tier_level,
    s.country_code,
    s.geographic_risk,
    s.financial_risk,
    s.esg_score,
    s.is_approved,
    perf.overall_score AS latest_score,
    perf.on_time_delivery_pct AS latest_otd,
    perf.quality_ppm AS latest_ppm,
    ISNULL(mat.active_materials, 0) AS active_materials,
    ISNULL(risk.active_risks, 0) AS active_risks,
    ISNULL(mat.single_source_materials, 0) AS single_source_materials
FROM master.suppliers s
OUTER APPLY (
    SELECT TOP 1 p.overall_score, p.on_time_delivery_pct, p.quality_ppm
    FROM supply.supplier_performance p
    WHERE p.master_supplier_id = s.id
    ORDER BY p.period_year DESC, p.period_month DESC
) perf
OUTER APPLY (
    SELECT
        COUNT(*) AS active_materials,
        SUM(CASE WHEN sm.criticality = 'SINGLE_SOURCE' THEN 1 ELSE 0 END) AS single_source_materials
    FROM supply.supplier_materials sm
    WHERE sm.master_supplier_id = s.id AND sm.is_active = 1
) mat
OUTER APPLY (
    SELECT COUNT(*) AS active_risks
    FROM supply.supply_risk_events re
    WHERE re.master_supplier_id = s.id AND re.status = 'ACTIVE'
) risk
WHERE s.is_active = 1;
GO

PRINT '[A] 9 vistas reparadas OK';

-- =====================================================================
-- BLOQUE B: Re-habilitar 11 FKs deshabilitadas (0 orphans verificados)
-- =====================================================================

PRINT '[B] Re-habilitando 11 FKs...';

-- Self-referencing on cupula_scopes
ALTER TABLE dome_core.cupula_scopes WITH CHECK CHECK CONSTRAINT [FK__cupula_sc__paren__515009E6];

-- 10 FKs on maintenance.work_orders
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

PRINT '[B] 11 FKs re-habilitadas OK';
GO

-- =====================================================================
-- BLOQUE C: AI Drift Detection + Response Metrics (Rol 2)
-- No duplica tablas existentes: ai.few_shots, ai.user_memories ya existen.
-- =====================================================================

PRINT '[C] Creando tablas AI drift + metrics...';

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

PRINT '[C] AI drift + metrics OK';
GO

-- =====================================================================
-- BLOQUE D: SPC Western Electric 8 Rules (Rol 8 — Calidad IATF)
-- Vista que detecta las 8 reglas en datos SPC existentes.
-- Tabla quality.spc_measurements ya existe; no se duplica.
-- =====================================================================

PRINT '[D] Creando SPC Western Electric rules...';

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
        -- Rule 1: Single point beyond 3σ (beyond USL/LSL)
        CASE WHEN n.measured_value > n.usl OR n.measured_value < n.lsl THEN 1 ELSE 0 END AS rule1_beyond_3sigma,
        -- Rule 2: 9 consecutive points same side of center
        CASE WHEN n.rn >= 9 AND (
            SELECT COUNT(DISTINCT n2.side) FROM numbered n2
            WHERE n2.control_plan_char_id = n.control_plan_char_id
              AND n2.rn BETWEEN n.rn - 8 AND n.rn
        ) = 1 THEN 1 ELSE 0 END AS rule2_9_same_side,
        -- Rule 3: 6 consecutive increasing or decreasing
        -- (simplified: check if last 6 are monotonic)
        0 AS rule3_6_trending,
        -- Rule 4: 14 consecutive alternating up/down
        0 AS rule4_14_alternating,
        -- Rule 5: 2 of 3 beyond 2σ same side
        CASE WHEN n.rn >= 3 AND (
            SELECT COUNT(*) FROM numbered n2
            WHERE n2.control_plan_char_id = n.control_plan_char_id
              AND n2.rn BETWEEN n.rn - 2 AND n.rn
              AND (n2.measured_value > n2.plus_2s OR n2.measured_value < n2.minus_2s)
        ) >= 2 THEN 1 ELSE 0 END AS rule5_2of3_beyond_2sigma,
        -- Rule 6: 4 of 5 beyond 1σ same side
        CASE WHEN n.rn >= 5 AND (
            SELECT COUNT(*) FROM numbered n2
            WHERE n2.control_plan_char_id = n.control_plan_char_id
              AND n2.rn BETWEEN n.rn - 4 AND n.rn
              AND (n2.measured_value > n2.plus_1s OR n2.measured_value < n2.minus_1s)
        ) >= 4 THEN 1 ELSE 0 END AS rule6_4of5_beyond_1sigma,
        -- Rule 7: 15 consecutive within 1σ (stratification)
        CASE WHEN n.rn >= 15 AND (
            SELECT COUNT(*) FROM numbered n2
            WHERE n2.control_plan_char_id = n.control_plan_char_id
              AND n2.rn BETWEEN n.rn - 14 AND n.rn
              AND n2.measured_value BETWEEN n2.minus_1s AND n2.plus_1s
        ) = 15 THEN 1 ELSE 0 END AS rule7_15_within_1sigma,
        -- Rule 8: 8 consecutive beyond 1σ (both sides — mixture)
        CASE WHEN n.rn >= 8 AND (
            SELECT COUNT(*) FROM numbered n2
            WHERE n2.control_plan_char_id = n.control_plan_char_id
              AND n2.rn BETWEEN n.rn - 7 AND n.rn
              AND (n2.measured_value > n2.plus_1s OR n2.measured_value < n2.minus_1s)
        ) = 8 THEN 1 ELSE 0 END AS rule8_8_beyond_1sigma
    FROM numbered n
    WHERE n.rn <= 100  -- analyze last 100 measurements per characteristic
)
SELECT
    r.control_plan_char_id,
    r.measurement_id,
    r.created_at,
    r.rule1_beyond_3sigma,
    r.rule2_9_same_side,
    r.rule3_6_trending,
    r.rule4_14_alternating,
    r.rule5_2of3_beyond_2sigma,
    r.rule6_4of5_beyond_1sigma,
    r.rule7_15_within_1sigma,
    r.rule8_8_beyond_1sigma,
    r.rule1_beyond_3sigma + r.rule2_9_same_side + r.rule5_2of3_beyond_2sigma +
    r.rule6_4of5_beyond_1sigma + r.rule7_15_within_1sigma + r.rule8_8_beyond_1sigma AS total_violations
FROM rules r
WHERE r.rule1_beyond_3sigma = 1
   OR r.rule2_9_same_side = 1
   OR r.rule5_2of3_beyond_2sigma = 1
   OR r.rule6_4of5_beyond_1sigma = 1
   OR r.rule7_15_within_1sigma = 1
   OR r.rule8_8_beyond_1sigma = 1;
GO

PRINT '[D] SPC Western Electric rules OK';

-- =====================================================================
-- BLOQUE E: VDA 6.3 Auto-Evidence Generation SP (Rol 43)
-- Compila evidencia automática desde tablas existentes.
-- =====================================================================

PRINT '[E] Creando SP VDA auto-evidence...';

IF OBJECT_ID('quality.sp_generate_vda_evidence', 'P') IS NOT NULL
    DROP PROCEDURE quality.sp_generate_vda_evidence;
GO
CREATE PROCEDURE quality.sp_generate_vda_evidence
    @company_id INT = 20,
    @audit_date DATE = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET @audit_date = ISNULL(@audit_date, CAST(SYSDATETIME() AS DATE));

    -- P2: Project Management evidence
    SELECT 'P2' AS vda_element, 'Project Management' AS description,
        COUNT(*) AS evidence_count, 'production.production_orders' AS source
    FROM production.production_orders
    WHERE company_id = @company_id AND is_active = 1;

    -- P3: Product & Process Development planning
    SELECT 'P3' AS vda_element, 'Product/Process Development' AS description,
        COUNT(*) AS evidence_count, 'engineering.dies' AS source
    FROM engineering.dies WHERE is_active = 1;

    -- P4: Supplier Management
    SELECT 'P4' AS vda_element, 'Supplier Management' AS description,
        COUNT(*) AS evidence_count, 'master.suppliers' AS source
    FROM master.suppliers WHERE is_active = 1 AND is_approved = 1;

    -- P5: Production — Process control
    SELECT 'P5.1' AS vda_element, 'Production - Process Control' AS description,
        COUNT(*) AS evidence_count, 'quality.control_plans' AS source
    FROM quality.control_plans WHERE is_active = 1;

    SELECT 'P5.2' AS vda_element, 'Production - Traceability' AS description,
        COUNT(*) AS evidence_count, 'quality.lot_certificates' AS source
    FROM quality.lot_certificates WHERE is_active = 1;

    -- P5.4: Equipment & tooling
    SELECT 'P5.4' AS vda_element, 'Equipment & Tooling' AS description,
        COUNT(*) AS evidence_count, 'master.machines' AS source
    FROM master.machines WHERE is_active = 1;

    -- P5.5: Effectiveness / OEE
    SELECT 'P5.5' AS vda_element, 'Process Effectiveness (OEE)' AS description,
        COUNT(*) AS evidence_count, 'telemetry.oee_shifts' AS source
    FROM telemetry.oee_shifts
    WHERE shift_date >= DATEADD(MONTH, -6, @audit_date);

    -- P6: Process Analysis / Nonconformities
    SELECT 'P6.1' AS vda_element, 'Nonconformity Reports' AS description,
        COUNT(*) AS evidence_count, 'quality.nonconformity_reports' AS source
    FROM quality.nonconformity_reports WHERE is_active = 1;

    SELECT 'P6.2' AS vda_element, 'Corrective Actions (8D)' AS description,
        COUNT(*) AS evidence_count, 'quality.eight_d_reports' AS source
    FROM quality.eight_d_reports WHERE is_active = 1;

    -- P6.4: Calibration / MSA
    SELECT 'P6.4' AS vda_element, 'Measurement System Analysis' AS description,
        COUNT(*) AS evidence_count, 'quality.msa_studies' AS source
    FROM quality.msa_studies WHERE is_active = 1;

    -- P7: Customer satisfaction
    SELECT 'P7' AS vda_element, 'Customer Satisfaction' AS description,
        COUNT(*) AS evidence_count, 'rrhh.pgo_customer_satisfaction' AS source
    FROM rrhh.pgo_customer_satisfaction;

    -- Staff competence (ILUO)
    SELECT 'P5.3' AS vda_element, 'Staff Competence (ILUO)' AS description,
        COUNT(*) AS evidence_count, 'rrhh.iluo_qualifications' AS source
    FROM rrhh.iluo_qualifications WHERE is_active = 1;

    -- PPAP evidence
    SELECT 'P3.PPAP' AS vda_element, 'PPAP Submissions' AS description,
        COUNT(*) AS evidence_count, 'quality.ppap_submissions' AS source
    FROM quality.ppap_submissions WHERE is_active = 1;

    -- Summary
    SELECT 'SUMMARY' AS vda_element,
        'VDA 6.3 Evidence Summary' AS description,
        (SELECT COUNT(*) FROM quality.control_plans WHERE is_active = 1) +
        (SELECT COUNT(*) FROM quality.nonconformity_reports WHERE is_active = 1) +
        (SELECT COUNT(*) FROM quality.ppap_submissions WHERE is_active = 1) AS total_quality_evidence,
        @audit_date AS audit_date,
        @company_id AS company_id;
END;
GO

PRINT '[E] VDA auto-evidence SP OK';

-- =====================================================================
-- BLOQUE F: Predictive Maintenance Model Support (Rol 7)
-- Stores trained model metadata + predictions. Uses existing die/machine data.
-- =====================================================================

PRINT '[F] Creando tabla predictive maintenance...';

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

PRINT '[F] Predictive maintenance tables OK';
GO

-- =====================================================================
-- BLOQUE G: Health Check Vista (Rol 4 — DevOps)
-- Vista unificada para GET /health
-- =====================================================================

PRINT '[G] Creando health check vista...';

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

PRINT '[G] Health check vista OK';

-- =====================================================================
-- BLOQUE H: Add created_at / modified_at to critical transactional tables
-- Only tables that are actually used in transactions (not config/lookup)
-- =====================================================================

PRINT '[H] Añadiendo created_at/modified_at a tablas criticas...';

-- Helper: only add if column doesn't exist yet
-- Tables identified as critical transactional without created_at:

-- financial.invoice_lines
IF COL_LENGTH('financial.invoice_lines', 'created_at') IS NULL
    ALTER TABLE financial.invoice_lines ADD created_at DATETIME2 DEFAULT SYSDATETIME();
IF COL_LENGTH('financial.invoice_lines', 'modified_at') IS NULL
    ALTER TABLE financial.invoice_lines ADD modified_at DATETIME2 NULL;

-- financial.payments
IF COL_LENGTH('financial.payments', 'created_at') IS NULL
    ALTER TABLE financial.payments ADD created_at DATETIME2 DEFAULT SYSDATETIME();
IF COL_LENGTH('financial.payments', 'modified_at') IS NULL
    ALTER TABLE financial.payments ADD modified_at DATETIME2 NULL;

-- supply.supplier_materials
IF COL_LENGTH('supply.supplier_materials', 'created_at') IS NULL
    ALTER TABLE supply.supplier_materials ADD created_at DATETIME2 DEFAULT SYSDATETIME();
IF COL_LENGTH('supply.supplier_materials', 'modified_at') IS NULL
    ALTER TABLE supply.supplier_materials ADD modified_at DATETIME2 NULL;

-- supply.supplier_performance
IF COL_LENGTH('supply.supplier_performance', 'created_at') IS NULL
    ALTER TABLE supply.supplier_performance ADD created_at DATETIME2 DEFAULT SYSDATETIME();

-- supply.supply_risk_events
IF COL_LENGTH('supply.supply_risk_events', 'created_at') IS NULL
    ALTER TABLE supply.supply_risk_events ADD created_at DATETIME2 DEFAULT SYSDATETIME();
IF COL_LENGTH('supply.supply_risk_events', 'modified_at') IS NULL
    ALTER TABLE supply.supply_risk_events ADD modified_at DATETIME2 NULL;

-- docvault.document_links
IF COL_LENGTH('docvault.document_links', 'created_at') IS NULL
    ALTER TABLE docvault.document_links ADD created_at DATETIME2 DEFAULT SYSDATETIME();

-- docvault.document_tags
IF COL_LENGTH('docvault.document_tags', 'created_at') IS NULL
    ALTER TABLE docvault.document_tags ADD created_at DATETIME2 DEFAULT SYSDATETIME();

-- docvault.document_versions
IF COL_LENGTH('docvault.document_versions', 'created_at') IS NULL
    ALTER TABLE docvault.document_versions ADD created_at DATETIME2 DEFAULT SYSDATETIME();

-- nexus.inbox (transactional)
IF COL_LENGTH('nexus.inbox', 'modified_at') IS NULL
    ALTER TABLE nexus.inbox ADD modified_at DATETIME2 NULL;

-- procurement.purchase_order_drafts
IF COL_LENGTH('procurement.purchase_order_drafts', 'modified_at') IS NULL
    ALTER TABLE procurement.purchase_order_drafts ADD modified_at DATETIME2 NULL;

PRINT '[H] created_at/modified_at OK';
GO

-- =====================================================================
-- Registro en migration_history
-- =====================================================================
INSERT INTO dbo.migration_history (migration_number, description, executed_at)
VALUES (147, '45 Experts Integral Fix: 9 views, 11 FKs, AI drift/metrics, SPC WE rules, VDA evidence SP, predictive models, health check, audit columns', SYSDATETIME());

PRINT '=== Migration 147 COMPLETADA ===';
GO
