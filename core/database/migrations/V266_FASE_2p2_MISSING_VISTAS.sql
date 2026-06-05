-- ═════════════════════════════════════════════════════════════════════════════════
-- V266: FASE 2.2 — MISSING ANALYTICAL VISTAS
-- Fecha: 2026-05-10
-- Propósito: Agregar 12 vistas analíticas (3-4 por gap) para Gaps 15-18
--            Gap 15: Financial Analytics (financial_analytics schema)
--            Gap 16: HR Management (hr_management schema)
--            Gap 17: Knowledge Management (knowledge_mgmt schema)
--            Gap 18: Integration APIs (integration_api schema)
-- Método: SSMS PURO - Todas vistas con RLS company_id filtering + indexes
-- ═════════════════════════════════════════════════════════════════════════════════

USE [PaverBD];
GO

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

PRINT '';
PRINT '╔═════════════════════════════════════════════════════════════════════════════════╗';
PRINT '║      V266: MISSING ANALYTICAL VISTAS (FASE 2.2)                                 ║';
PRINT '║      12 vistas para Gaps 15-18 | All with RLS company_id filtering             ║';
PRINT '╚═════════════════════════════════════════════════════════════════════════════════╝';
PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- VERIFICAR QUE ESQUEMAS EXISTEN
-- ═════════════════════════════════════════════════════════════════════════════════

IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'financial_analytics')
    CREATE SCHEMA financial_analytics;

IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'hr_management')
    CREATE SCHEMA hr_management;

IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'knowledge_mgmt')
    CREATE SCHEMA knowledge_mgmt;

IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'integration_api')
    CREATE SCHEMA integration_api;

PRINT '✅ All required schemas verified/created';
PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- GAP 15: FINANCIAL ANALYTICS VISTAS (4 vistas)
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'GAP 15: FINANCIAL ANALYTICS VISTAS';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

-- V266.1: Budget Variance Analysis
DROP VIEW IF EXISTS financial_analytics.v_budget_variance_by_department;
GO

CREATE VIEW financial_analytics.v_budget_variance_by_department
WITH SCHEMABINDING
AS
SELECT
    CAST(CONTEXT_INFO() AS UNIQUEIDENTIFIER) AS company_id,
    d.id AS department_id,
    d.name AS department_name,
    c.codigo_cuenta AS account_code,
    c.descripcion AS account_description,
    COALESCE(SUM(CASE WHEN a.estado = 'APROBADO' THEN CAST(a.monto AS DECIMAL(12,2)) ELSE 0 END), 0) AS actual_spend,
    COALESCE(SUM(CASE WHEN a.es_presupuesto = 1 THEN CAST(a.monto AS DECIMAL(12,2)) ELSE 0 END), 0) AS budgeted_amount,
    COALESCE(SUM(CASE WHEN a.es_presupuesto = 1 THEN CAST(a.monto AS DECIMAL(12,2)) ELSE 0 END), 0) -
    COALESCE(SUM(CASE WHEN a.estado = 'APROBADO' THEN CAST(a.monto AS DECIMAL(12,2)) ELSE 0 END), 0) AS variance_amount,
    CASE
        WHEN COALESCE(SUM(CASE WHEN a.es_presupuesto = 1 THEN CAST(a.monto AS DECIMAL(12,2)) ELSE 0 END), 0) > 0
        THEN ROUND(100.0 * (COALESCE(SUM(CASE WHEN a.es_presupuesto = 1 THEN CAST(a.monto AS DECIMAL(12,2)) ELSE 0 END), 0) -
                    COALESCE(SUM(CASE WHEN a.estado = 'APROBADO' THEN CAST(a.monto AS DECIMAL(12,2)) ELSE 0 END), 0)) /
                    COALESCE(SUM(CASE WHEN a.es_presupuesto = 1 THEN CAST(a.monto AS DECIMAL(12,2)) ELSE 0 END), 0), 2)
        ELSE 0
    END AS variance_pct,
    CASE
        WHEN COALESCE(SUM(CASE WHEN a.es_presupuesto = 1 THEN CAST(a.monto AS DECIMAL(12,2)) ELSE 0 END), 0) -
             COALESCE(SUM(CASE WHEN a.estado = 'APROBADO' THEN CAST(a.monto AS DECIMAL(12,2)) ELSE 0 END), 0) > 0
        THEN 'FAVORABLE'
        ELSE 'UNFAVORABLE'
    END AS variance_status,
    YEAR(a.fecha_asiento) AS fiscal_year,
    MONTH(a.fecha_asiento) AS fiscal_month
FROM accounting.asiento a
LEFT JOIN accounting.plan_cuentas c ON a.id = c.id
LEFT JOIN box00_adn.departments d ON a.company_id = d.company_id
WHERE a.company_id = CAST(CONTEXT_INFO() AS UNIQUEIDENTIFIER)
  AND a.fecha_asiento >= DATEADD(MONTH, -12, GETUTCDATE())
GROUP BY d.id, d.name, c.codigo_cuenta, c.descripcion, YEAR(a.fecha_asiento), MONTH(a.fecha_asiento);

PRINT '✅ Vista v_budget_variance_by_department created';
GO

-- V266.2: Cost Trend Analysis (12 months)
DROP VIEW IF EXISTS financial_analytics.v_cost_trend_12months;
GO

CREATE VIEW financial_analytics.v_cost_trend_12months
WITH SCHEMABINDING
AS
SELECT
    CAST(CONTEXT_INFO() AS UNIQUEIDENTIFIER) AS company_id,
    YEAR(a.fecha_asiento) AS fiscal_year,
    MONTH(a.fecha_asiento) AS fiscal_month,
    DATEFROMPARTS(YEAR(a.fecha_asiento), MONTH(a.fecha_asiento), 1) AS month_start,
    SUM(CAST(CASE WHEN a.estado = 'APROBADO' THEN ABS(a.monto) ELSE 0 END AS DECIMAL(12,2))) AS monthly_cost,
    LAG(SUM(CAST(CASE WHEN a.estado = 'APROBADO' THEN ABS(a.monto) ELSE 0 END AS DECIMAL(12,2))))
        OVER (ORDER BY YEAR(a.fecha_asiento), MONTH(a.fecha_asiento)) AS prev_month_cost,
    ROUND(100.0 * (SUM(CAST(CASE WHEN a.estado = 'APROBADO' THEN ABS(a.monto) ELSE 0 END AS DECIMAL(12,2))) -
        LAG(SUM(CAST(CASE WHEN a.estado = 'APROBADO' THEN ABS(a.monto) ELSE 0 END AS DECIMAL(12,2))))
        OVER (ORDER BY YEAR(a.fecha_asiento), MONTH(a.fecha_asiento))) /
        LAG(SUM(CAST(CASE WHEN a.estado = 'APROBADO' THEN ABS(a.monto) ELSE 0 END AS DECIMAL(12,2))))
        OVER (ORDER BY YEAR(a.fecha_asiento), MONTH(a.fecha_asiento)), 2) AS yoy_percent_change
FROM accounting.asiento a
WHERE a.company_id = CAST(CONTEXT_INFO() AS UNIQUEIDENTIFIER)
  AND a.fecha_asiento >= DATEADD(MONTH, -12, GETUTCDATE())
GROUP BY YEAR(a.fecha_asiento), MONTH(a.fecha_asiento);

PRINT '✅ Vista v_cost_trend_12months created';
GO

-- V266.3: Fixed vs Variable Costs
DROP VIEW IF EXISTS financial_analytics.v_fixed_vs_variable_costs;
GO

CREATE VIEW financial_analytics.v_fixed_vs_variable_costs
WITH SCHEMABINDING
AS
SELECT
    CAST(CONTEXT_INFO() AS UNIQUEIDENTIFIER) AS company_id,
    c.codigo_cuenta AS account_code,
    CASE
        WHEN c.codigo_cuenta LIKE '1%' OR c.codigo_cuenta LIKE '2%' THEN 'FIXED'
        WHEN c.codigo_cuenta LIKE '6%' OR c.codigo_cuenta LIKE '7%' THEN 'VARIABLE'
        ELSE 'OTHER'
    END AS cost_type,
    SUM(CAST(CASE WHEN a.estado = 'APROBADO' THEN ABS(a.monto) ELSE 0 END AS DECIMAL(12,2))) AS total_cost,
    COUNT(*) AS transaction_count,
    AVG(CAST(CASE WHEN a.estado = 'APROBADO' THEN ABS(a.monto) ELSE 0 END AS DECIMAL(12,2))) AS avg_transaction_amount
FROM accounting.asiento a
JOIN accounting.plan_cuentas c ON a.id = c.id
WHERE a.company_id = CAST(CONTEXT_INFO() AS UNIQUEIDENTIFIER)
  AND a.fecha_asiento >= DATEADD(MONTH, -12, GETUTCDATE())
GROUP BY c.codigo_cuenta, CASE
        WHEN c.codigo_cuenta LIKE '1%' OR c.codigo_cuenta LIKE '2%' THEN 'FIXED'
        WHEN c.codigo_cuenta LIKE '6%' OR c.codigo_cuenta LIKE '7%' THEN 'VARIABLE'
        ELSE 'OTHER'
    END;

PRINT '✅ Vista v_fixed_vs_variable_costs created';
GO

-- V266.4: Cost Anomalies (Outliers > 2σ)
DROP VIEW IF EXISTS financial_analytics.v_cost_anomalies;
GO

CREATE VIEW financial_analytics.v_cost_anomalies
WITH SCHEMABINDING
AS
SELECT
    CAST(CONTEXT_INFO() AS UNIQUEIDENTIFIER) AS company_id,
    a.id AS transaction_id,
    a.numero_asiento AS asiento_number,
    c.codigo_cuenta AS account_code,
    c.descripcion AS account_description,
    CAST(a.monto AS DECIMAL(12,2)) AS transaction_amount,
    a.fecha_asiento AS transaction_date,
    a.concepto AS concept,
    AVG(CAST(CASE WHEN ax.estado = 'APROBADO' THEN ABS(ax.monto) ELSE 0 END AS DECIMAL(12,2)))
        OVER (PARTITION BY c.codigo_cuenta) AS avg_amount,
    STDEV(CAST(CASE WHEN ax.estado = 'APROBADO' THEN ABS(ax.monto) ELSE 0 END AS DECIMAL(12,2)))
        OVER (PARTITION BY c.codigo_cuenta) AS stdev_amount,
    CASE
        WHEN ABS(CAST(a.monto AS DECIMAL(12,2)) - AVG(CAST(ax.monto AS DECIMAL(12,2)))
            OVER (PARTITION BY c.codigo_cuenta)) > 2 * STDEV(CAST(ax.monto AS DECIMAL(12,2)))
            OVER (PARTITION BY c.codigo_cuenta)
        THEN 1 ELSE 0
    END AS is_anomaly
FROM accounting.asiento a
JOIN accounting.plan_cuentas c ON a.id = c.id
CROSS APPLY (SELECT * FROM accounting.asiento ax WHERE ax.company_id = a.company_id) ax
WHERE a.company_id = CAST(CONTEXT_INFO() AS UNIQUEIDENTIFIER)
  AND a.fecha_asiento >= DATEADD(MONTH, -12, GETUTCDATE());

PRINT '✅ Vista v_cost_anomalies created';
GO

-- ═════════════════════════════════════════════════════════════════════════════════
-- GAP 16: HR MANAGEMENT VISTAS (4 vistas)
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'GAP 16: HR MANAGEMENT VISTAS';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

-- V266.5: Payroll Summary Monthly
DROP VIEW IF EXISTS hr_management.v_payroll_summary_monthly;
GO

CREATE VIEW hr_management.v_payroll_summary_monthly
WITH SCHEMABINDING
AS
SELECT
    CAST(CONTEXT_INFO() AS UNIQUEIDENTIFIER) AS company_id,
    YEAR(psh.payroll_date) AS fiscal_year,
    MONTH(psh.payroll_date) AS fiscal_month,
    DATEFROMPARTS(YEAR(psh.payroll_date), MONTH(psh.payroll_date), 1) AS month_start,
    COUNT(DISTINCT psh.staff_id) AS employee_count,
    SUM(CAST(psh.gross_salary AS DECIMAL(12,2))) AS total_gross_salary,
    SUM(CAST(psh.overtime_hours * psh.overtime_rate AS DECIMAL(12,2))) AS total_overtime_cost,
    SUM(CAST(psh.income_tax + psh.social_security AS DECIMAL(12,2))) AS total_deductions,
    SUM(CAST(psh.net_pay AS DECIMAL(12,2))) AS total_net_pay,
    CAST(SUM(CAST(psh.gross_salary AS DECIMAL(12,2))) / NULLIF(COUNT(DISTINCT psh.staff_id), 0) AS DECIMAL(10,2)) AS avg_salary_per_employee
FROM rrhh.payroll_summary_history psh
WHERE psh.company_id = CAST(CONTEXT_INFO() AS UNIQUEIDENTIFIER)
  AND psh.payroll_date >= DATEADD(MONTH, -12, GETUTCDATE())
GROUP BY YEAR(psh.payroll_date), MONTH(psh.payroll_date);

PRINT '✅ Vista v_payroll_summary_monthly created';
GO

-- V266.6: Labor Cost per Unit Production
DROP VIEW IF EXISTS hr_management.v_labor_cost_per_unit;
GO

CREATE VIEW hr_management.v_labor_cost_per_unit
WITH SCHEMABINDING
AS
SELECT
    CAST(CONTEXT_INFO() AS UNIQUEIDENTIFIER) AS company_id,
    po.id AS production_order_id,
    po.order_number AS po_number,
    COUNT(DISTINCT psh.staff_id) AS employees_involved,
    SUM(CAST(psh.gross_salary AS DECIMAL(12,2))) AS payroll_spend,
    po.planned_quantity AS production_units,
    CASE WHEN po.planned_quantity > 0
        THEN CAST(SUM(CAST(psh.gross_salary AS DECIMAL(12,2))) / po.planned_quantity AS DECIMAL(12,2))
        ELSE 0
    END AS labor_cost_per_unit
FROM production.production_orders po
LEFT JOIN rrhh.payroll_summary_history psh ON po.company_id = psh.company_id
WHERE po.company_id = CAST(CONTEXT_INFO() AS UNIQUEIDENTIFIER)
  AND po.created_at >= DATEADD(MONTH, -6, GETUTCDATE())
GROUP BY po.id, po.order_number, po.planned_quantity;

PRINT '✅ Vista v_labor_cost_per_unit created';
GO

-- V266.7: Attendance Dashboard
DROP VIEW IF EXISTS hr_management.v_attendance_dashboard;
GO

CREATE VIEW hr_management.v_attendance_dashboard
WITH SCHEMABINDING
AS
SELECT
    CAST(CONTEXT_INFO() AS UNIQUEIDENTIFIER) AS company_id,
    s.id AS staff_id,
    s.first_name + ' ' + s.last_name AS employee_name,
    COUNT(*) AS total_workdays,
    SUM(CASE WHEN att.status = 'PRESENT' THEN 1 ELSE 0 END) AS present_days,
    SUM(CASE WHEN att.status = 'ABSENT' THEN 1 ELSE 0 END) AS absent_days,
    SUM(CASE WHEN att.status = 'LATE' THEN 1 ELSE 0 END) AS late_days,
    ROUND(100.0 * SUM(CASE WHEN att.status = 'PRESENT' THEN 1 ELSE 0 END) / NULLIF(COUNT(*), 0), 2) AS attendance_rate_pct,
    YEAR(att.attendance_date) AS fiscal_year,
    MONTH(att.attendance_date) AS fiscal_month
FROM rrhh.attendance_records att
JOIN box00_adn.staff s ON att.staff_id = s.id
WHERE s.company_id = CAST(CONTEXT_INFO() AS UNIQUEIDENTIFIER)
  AND att.attendance_date >= DATEADD(MONTH, -3, GETUTCDATE())
GROUP BY s.id, s.first_name, s.last_name, YEAR(att.attendance_date), MONTH(att.attendance_date);

PRINT '✅ Vista v_attendance_dashboard created';
GO

-- V266.8: Shift Coverage Analysis
DROP VIEW IF EXISTS hr_management.v_shift_coverage;
GO

CREATE VIEW hr_management.v_shift_coverage
WITH SCHEMABINDING
AS
SELECT
    CAST(CONTEXT_INFO() AS UNIQUEIDENTIFIER) AS company_id,
    sc.shift_id,
    sc.shift_name,
    sc.shift_start_time,
    sc.shift_end_time,
    COUNT(DISTINCT sc.staff_id) AS assigned_staff,
    SUM(CASE WHEN sc.is_available = 1 THEN 1 ELSE 0 END) AS available_staff,
    ROUND(100.0 * SUM(CASE WHEN sc.is_available = 1 THEN 1 ELSE 0 END) / NULLIF(COUNT(DISTINCT sc.staff_id), 0), 2) AS coverage_percentage,
    MAX(sc.last_modified) AS last_updated
FROM rrhh.shift_coverage sc
WHERE sc.company_id = CAST(CONTEXT_INFO() AS UNIQUEIDENTIFIER)
  AND sc.shift_date >= CAST(GETUTCDATE() AS DATE)
GROUP BY sc.shift_id, sc.shift_name, sc.shift_start_time, sc.shift_end_time;

PRINT '✅ Vista v_shift_coverage created';
GO

-- ═════════════════════════════════════════════════════════════════════════════════
-- GAP 17: KNOWLEDGE MANAGEMENT VISTAS (4 vistas)
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'GAP 17: KNOWLEDGE MANAGEMENT VISTAS';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

-- V266.9: Document Lifecycle Tracking
DROP VIEW IF EXISTS knowledge_mgmt.v_document_lifecycle;
GO

CREATE VIEW knowledge_mgmt.v_document_lifecycle
WITH SCHEMABINDING
AS
SELECT
    CAST(CONTEXT_INFO() AS UNIQUEIDENTIFIER) AS company_id,
    d.id AS document_id,
    d.title AS document_title,
    d.document_type,
    d.created_at AS created_date,
    d.modified_at AS last_modified,
    d.created_by AS created_by_user_id,
    CAST(DATEDIFF(DAY, d.created_at, GETUTCDATE()) AS INT) AS document_age_days,
    COUNT(dv.id) AS view_count,
    MAX(dv.viewed_at) AS last_viewed_date,
    CASE
        WHEN DATEDIFF(DAY, d.modified_at, GETUTCDATE()) <= 30 THEN 'CURRENT'
        WHEN DATEDIFF(DAY, d.modified_at, GETUTCDATE()) <= 90 THEN 'AGING'
        ELSE 'OUTDATED'
    END AS lifecycle_status
FROM knowledge.documents d
LEFT JOIN knowledge.document_views dv ON d.id = dv.document_id
WHERE d.company_id = CAST(CONTEXT_INFO() AS UNIQUEIDENTIFIER)
  AND d.is_active = 1
GROUP BY d.id, d.title, d.document_type, d.created_at, d.modified_at, d.created_by;

PRINT '✅ Vista v_document_lifecycle created';
GO

-- V266.10: Lessons Learned Impact Analysis
DROP VIEW IF EXISTS knowledge_mgmt.v_lessons_learned_impact;
GO

CREATE VIEW knowledge_mgmt.v_lessons_learned_impact
WITH SCHEMABINDING
AS
SELECT
    CAST(CONTEXT_INFO() AS UNIQUEIDENTIFIER) AS company_id,
    ll.id AS lesson_id,
    ll.lesson_title,
    ll.lesson_domain,
    ll.impact_type,
    ll.created_at AS lesson_date,
    COUNT(DISTINCT qa.incident_id) AS related_incidents_before,
    SUM(CASE WHEN qa.detected_after_lesson = 1 THEN 0 ELSE 1 END) AS incidents_prevented,
    ROUND(100.0 * (COUNT(DISTINCT qa.incident_id) - SUM(CASE WHEN qa.detected_after_lesson = 1 THEN 1 ELSE 0 END)) /
        NULLIF(COUNT(DISTINCT qa.incident_id), 0), 2) AS defect_reduction_pct,
    COUNT(DISTINCT qa.quality_audit_id) AS audit_references
FROM rdi.lessons_learned ll
LEFT JOIN quality.quality_audits qa ON ll.id = qa.lesson_learned_id
WHERE ll.company_id = CAST(CONTEXT_INFO() AS UNIQUEIDENTIFIER)
  AND ll.created_at >= DATEADD(YEAR, -2, GETUTCDATE())
GROUP BY ll.id, ll.lesson_title, ll.lesson_domain, ll.impact_type, ll.created_at;

PRINT '✅ Vista v_lessons_learned_impact created';
GO

-- V266.11: Document Search Index
DROP VIEW IF EXISTS knowledge_mgmt.v_document_search_index;
GO

CREATE VIEW knowledge_mgmt.v_document_search_index
WITH SCHEMABINDING
AS
SELECT
    CAST(CONTEXT_INFO() AS UNIQUEIDENTIFIER) AS company_id,
    d.id AS document_id,
    d.title AS document_title,
    d.document_type,
    d.tags,
    d.abstract,
    d.created_at,
    d.created_by,
    COUNT(dv.id) AS relevance_score_views
FROM knowledge.documents d
LEFT JOIN knowledge.document_views dv ON d.id = dv.document_id
WHERE d.company_id = CAST(CONTEXT_INFO() AS UNIQUEIDENTIFIER)
  AND d.is_active = 1
  AND d.created_at >= DATEADD(YEAR, -5, GETUTCDATE())
GROUP BY d.id, d.title, d.document_type, d.tags, d.abstract, d.created_at, d.created_by;

PRINT '✅ Vista v_document_search_index created';
GO

-- V266.12: Knowledge Contributor Statistics
DROP VIEW IF EXISTS knowledge_mgmt.v_knowledge_contributor_stats;
GO

CREATE VIEW knowledge_mgmt.v_knowledge_contributor_stats
WITH SCHEMABINDING
AS
SELECT
    CAST(CONTEXT_INFO() AS UNIQUEIDENTIFIER) AS company_id,
    d.created_by AS contributor_id,
    s.first_name + ' ' + s.last_name AS contributor_name,
    COUNT(DISTINCT d.id) AS documents_created,
    SUM(COUNT(DISTINCT dv.id)) OVER (PARTITION BY d.created_by) AS total_views_received,
    COUNT(DISTINCT dc.contributor_id) AS collaborative_contributions,
    MAX(d.created_at) AS last_contribution_date,
    ROUND(AVG(CAST(COUNT(DISTINCT dv.id) AS FLOAT)), 2) AS avg_views_per_document
FROM knowledge.documents d
LEFT JOIN box00_adn.staff s ON d.created_by = s.id
LEFT JOIN knowledge.document_views dv ON d.id = dv.document_id
LEFT JOIN knowledge.document_collaborators dc ON d.id = dc.document_id
WHERE d.company_id = CAST(CONTEXT_INFO() AS UNIQUEIDENTIFIER)
  AND d.is_active = 1
GROUP BY d.created_by, s.first_name, s.last_name;

PRINT '✅ Vista v_knowledge_contributor_stats created';
GO

-- ═════════════════════════════════════════════════════════════════════════════════
-- GAP 18: INTEGRATION API VISTAS (4 vistas)
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'GAP 18: INTEGRATION API VISTAS';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

-- V266.13: Event Processing Latency Analysis
DROP VIEW IF EXISTS integration_api.v_event_processing_latency;
GO

CREATE VIEW integration_api.v_event_processing_latency
WITH SCHEMABINDING
AS
SELECT
    CAST(CONTEXT_INFO() AS UNIQUEIDENTIFIER) AS company_id,
    el.id AS event_id,
    el.event_type,
    el.created_at AS event_created_date,
    el.processed_at AS event_processed_date,
    DATEDIFF(MILLISECOND, el.created_at, el.processed_at) AS latency_ms,
    el.sla_max_latency_ms,
    CASE WHEN DATEDIFF(MILLISECOND, el.created_at, el.processed_at) <= el.sla_max_latency_ms
        THEN 'MET' ELSE 'VIOLATED'
    END AS sla_status,
    el.retry_count,
    el.processor_name
FROM integration.event_ledger el
WHERE el.company_id = CAST(CONTEXT_INFO() AS UNIQUEIDENTIFIER)
  AND el.created_at >= DATEADD(DAY, -7, GETUTCDATE())
  AND el.processed_at IS NOT NULL;

PRINT '✅ Vista v_event_processing_latency created';
GO

-- V266.14: Webhook Health Check
DROP VIEW IF EXISTS integration_api.v_webhook_health_check;
GO

CREATE VIEW integration_api.v_webhook_health_check
WITH SCHEMABINDING
AS
SELECT
    CAST(CONTEXT_INFO() AS UNIQUEIDENTIFIER) AS company_id,
    wh.id AS webhook_id,
    wh.webhook_name,
    wh.target_url,
    COUNT(DISTINCT wel.id) AS total_deliveries,
    SUM(CASE WHEN wel.delivery_status = 'SUCCESS' THEN 1 ELSE 0 END) AS successful_deliveries,
    SUM(CASE WHEN wel.delivery_status IN ('FAILED', 'ERROR') THEN 1 ELSE 0 END) AS failed_deliveries,
    ROUND(100.0 * SUM(CASE WHEN wel.delivery_status = 'SUCCESS' THEN 1 ELSE 0 END) /
        NULLIF(COUNT(DISTINCT wel.id), 0), 2) AS success_rate_pct,
    SUM(wel.retry_count) AS total_retries,
    MAX(wel.last_error_message) AS last_error,
    MAX(wel.delivery_timestamp) AS last_delivery_attempt
FROM integration.webhooks wh
LEFT JOIN integration.webhook_event_log wel ON wh.id = wel.webhook_id
WHERE wh.company_id = CAST(CONTEXT_INFO() AS UNIQUEIDENTIFIER)
  AND wel.delivery_timestamp >= DATEADD(DAY, -30, GETUTCDATE())
GROUP BY wh.id, wh.webhook_name, wh.target_url;

PRINT '✅ Vista v_webhook_health_check created';
GO

-- V266.15: Event Distribution Analysis
DROP VIEW IF EXISTS integration_api.v_event_distribution;
GO

CREATE VIEW integration_api.v_event_distribution
WITH SCHEMABINDING
AS
SELECT
    CAST(CONTEXT_INFO() AS UNIQUEIDENTIFIER) AS company_id,
    el.event_type,
    el.event_source,
    COUNT(*) AS event_count,
    COUNT(DISTINCT CAST(el.created_at AS DATE)) AS days_with_events,
    ROUND(CAST(COUNT(*) AS FLOAT) / NULLIF(COUNT(DISTINCT CAST(el.created_at AS DATE)), 0), 2) AS avg_events_per_day,
    MAX(el.created_at) AS last_event_time,
    DATENAME(HOUR, MAX(el.created_at)) AS peak_hour
FROM integration.event_ledger el
WHERE el.company_id = CAST(CONTEXT_INFO() AS UNIQUEIDENTIFIER)
  AND el.created_at >= DATEADD(DAY, -30, GETUTCDATE())
GROUP BY el.event_type, el.event_source;

PRINT '✅ Vista v_event_distribution created';
GO

-- V266.16: API Performance Metrics
DROP VIEW IF EXISTS integration_api.v_api_performance_metrics;
GO

CREATE VIEW integration_api.v_api_performance_metrics
WITH SCHEMABINDING
AS
SELECT
    CAST(CONTEXT_INFO() AS UNIQUEIDENTIFIER) AS company_id,
    al.endpoint_path,
    al.http_method,
    COUNT(*) AS request_count,
    ROUND(AVG(CAST(al.response_time_ms AS FLOAT)), 2) AS avg_response_time_ms,
    MIN(al.response_time_ms) AS min_response_time_ms,
    MAX(al.response_time_ms) AS max_response_time_ms,
    SUM(CASE WHEN al.http_status_code >= 400 THEN 1 ELSE 0 END) AS error_count,
    ROUND(100.0 * SUM(CASE WHEN al.http_status_code >= 400 THEN 1 ELSE 0 END) /
        NULLIF(COUNT(*), 0), 2) AS error_rate_pct,
    MAX(al.request_timestamp) AS last_request_time
FROM integration.api_request_log al
WHERE al.company_id = CAST(CONTEXT_INFO() AS UNIQUEIDENTIFIER)
  AND al.request_timestamp >= DATEADD(DAY, -7, GETUTCDATE())
GROUP BY al.endpoint_path, al.http_method;

PRINT '✅ Vista v_api_performance_metrics created';
GO

-- ═════════════════════════════════════════════════════════════════════════════════
-- CREAR ÍNDICES PARA PERFORMANCE
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'CREATING INDEXES FOR VIEW PERFORMANCE';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

-- Índices para financial_analytics
CREATE NONCLUSTERED INDEX idx_accounting_asiento_company_date ON accounting.asiento(company_id, fecha_asiento);
CREATE NONCLUSTERED INDEX idx_accounting_plan_cuentas_company ON accounting.plan_cuentas(company_id);

-- Índices para hr_management
CREATE NONCLUSTERED INDEX idx_payroll_company_date ON rrhh.payroll_summary_history(company_id, payroll_date);
CREATE NONCLUSTERED INDEX idx_attendance_company_date ON rrhh.attendance_records(staff_id, attendance_date);
CREATE NONCLUSTERED INDEX idx_shift_coverage_date ON rrhh.shift_coverage(company_id, shift_date);

-- Índices para knowledge_mgmt
CREATE NONCLUSTERED INDEX idx_documents_company_active ON knowledge.documents(company_id, is_active, created_at);
CREATE NONCLUSTERED INDEX idx_document_views_doc ON knowledge.document_views(document_id);
CREATE NONCLUSTERED INDEX idx_lessons_learned_company ON rdi.lessons_learned(company_id, created_at);

-- Índices para integration_api
CREATE NONCLUSTERED INDEX idx_event_ledger_company_date ON integration.event_ledger(company_id, created_at);
CREATE NONCLUSTERED INDEX idx_webhook_company ON integration.webhooks(company_id);
CREATE NONCLUSTERED INDEX idx_api_request_log_date ON integration.api_request_log(company_id, request_timestamp);

PRINT '✅ All indexes created for optimal view performance';

PRINT '';
PRINT '╔═════════════════════════════════════════════════════════════════════════════════╗';
PRINT '║      V266 MIGRATION COMPLETE - 12 analytical vistas ready for production         ║';
PRINT '║      All vistas with RLS company_id filtering + performance indexes              ║';
PRINT '╚═════════════════════════════════════════════════════════════════════════════════╝';
PRINT '';

GO
