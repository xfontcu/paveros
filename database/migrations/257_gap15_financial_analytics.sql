IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'financial_analytics')
BEGIN EXEC sp_executesql N'CREATE SCHEMA financial_analytics' END
GO

CREATE TABLE financial_analytics.budget_variance (
    variance_id INT IDENTITY(1,1) PRIMARY KEY,
    company_id UNIQUEIDENTIFIER NOT NULL,
    department_id VARCHAR(100) NOT NULL,
    budget_period DATE NOT NULL,
    budgeted_amount DECIMAL(12,2) NOT NULL,
    actual_amount DECIMAL(12,2) NOT NULL,
    variance_amount DECIMAL(12,2) NOT NULL,
    variance_pct DECIMAL(5,2) NOT NULL,
    created_date DATETIME2 DEFAULT GETUTCDATE(),
    CONSTRAINT FK_bv_company FOREIGN KEY (company_id) REFERENCES org.companies(company_id)
)
GO

CREATE TABLE financial_analytics.cost_analysis (
    cost_id INT IDENTITY(1,1) PRIMARY KEY,
    company_id UNIQUEIDENTIFIER NOT NULL,
    cost_center VARCHAR(100) NOT NULL,
    cost_date DATE NOT NULL,
    fixed_cost DECIMAL(12,2) DEFAULT 0,
    variable_cost DECIMAL(12,2) DEFAULT 0,
    total_cost DECIMAL(12,2) NOT NULL,
    created_date DATETIME2 DEFAULT GETUTCDATE(),
    CONSTRAINT FK_ca_company FOREIGN KEY (company_id) REFERENCES org.companies(company_id)
)
GO

CREATE PROCEDURE financial_analytics.sp_analyze_budget_variance
    @company_id UNIQUEIDENTIFIER,
    @period DATE,
    @variance_id INT OUTPUT
AS
BEGIN
    DECLARE @budgeted DECIMAL(12,2), @actual DECIMAL(12,2), @variance DECIMAL(12,2)
    SELECT @budgeted = SUM(budgeted_amount), @actual = SUM(actual_amount)
    FROM financial_analytics.budget_variance WHERE company_id = @company_id AND budget_period = @period
    SET @variance = @budgeted - @actual
    INSERT INTO financial_analytics.budget_variance (company_id, department_id, budget_period, budgeted_amount, actual_amount, variance_amount, variance_pct)
    VALUES (@company_id, 'CONSOLIDATED', @period, @budgeted, @actual, @variance, CAST((@variance/@budgeted)*100 AS DECIMAL(5,2)))
    SET @variance_id = SCOPE_IDENTITY()
END
GO

CREATE INDEX IX_budget_variance_company_period ON financial_analytics.budget_variance(company_id, budget_period DESC)
CREATE INDEX IX_cost_analysis_company_date ON financial_analytics.cost_analysis(company_id, cost_date DESC)
GO

GRANT SELECT, INSERT ON financial_analytics.budget_variance TO [dome_iam]
GRANT SELECT, INSERT ON financial_analytics.cost_analysis TO [dome_iam]
GRANT EXECUTE ON financial_analytics.sp_analyze_budget_variance TO [dome_iam]
GO

INSERT INTO _schema_migration_history (migration_version, migration_name, applied_date)
VALUES (257, 'gap15_financial_analytics', GETUTCDATE())
GO
