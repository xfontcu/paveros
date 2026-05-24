IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'quality_advanced')
BEGIN EXEC sp_executesql N'CREATE SCHEMA quality_advanced' END
GO

CREATE TABLE quality_advanced.spc_samples (
    sample_id INT IDENTITY(1,1) PRIMARY KEY,
    company_id UNIQUEIDENTIFIER NOT NULL,
    product_id VARCHAR(100) NOT NULL,
    sample_date DATETIME2 DEFAULT GETUTCDATE(),
    sample_value DECIMAL(12,4) NOT NULL,
    lower_spec_limit DECIMAL(12,4) NULL,
    upper_spec_limit DECIMAL(12,4) NULL,
    created_date DATETIME2 DEFAULT GETUTCDATE(),
    CONSTRAINT FK_spc_company FOREIGN KEY (company_id) REFERENCES org.companies(company_id)
)
GO

CREATE TABLE quality_advanced.process_capability (
    cpk_id INT IDENTITY(1,1) PRIMARY KEY,
    company_id UNIQUEIDENTIFIER NOT NULL,
    product_id VARCHAR(100) NOT NULL,
    measurement_date DATE NOT NULL,
    cpk DECIMAL(10,4) NOT NULL,
    ppk DECIMAL(10,4) NOT NULL,
    process_mean DECIMAL(12,4) NOT NULL,
    process_sigma DECIMAL(12,4) NOT NULL,
    is_capable BIT DEFAULT 0,
    created_date DATETIME2 DEFAULT GETUTCDATE(),
    CONSTRAINT FK_cpk_company FOREIGN KEY (company_id) REFERENCES org.companies(company_id)
)
GO

CREATE TABLE quality_advanced.defect_analysis (
    defect_id INT IDENTITY(1,1) PRIMARY KEY,
    company_id UNIQUEIDENTIFIER NOT NULL,
    defect_type VARCHAR(100) NOT NULL,
    defect_count INT DEFAULT 0,
    defect_date DATE NOT NULL,
    root_cause VARCHAR(255) NULL,
    corrective_action NVARCHAR(2000) NULL,
    created_date DATETIME2 DEFAULT GETUTCDATE(),
    CONSTRAINT FK_defect_company FOREIGN KEY (company_id) REFERENCES org.companies(company_id)
)
GO

CREATE PROCEDURE quality_advanced.sp_calculate_cpk
    @company_id UNIQUEIDENTIFIER,
    @product_id VARCHAR(100),
    @lsl DECIMAL(12,4),
    @usl DECIMAL(12,4),
    @cpk_id INT OUTPUT
AS
BEGIN
    DECLARE @mean DECIMAL(12,4), @sigma DECIMAL(12,4), @cpk DECIMAL(10,4), @ppk DECIMAL(10,4)
    SELECT @mean = AVG(sample_value), @sigma = STDEV(sample_value)
    FROM quality_advanced.spc_samples WHERE product_id = @product_id AND company_id = @company_id
    IF @sigma > 0
    BEGIN
        SET @cpk = MIN(((@mean - @lsl) / (3 * @sigma)), ((@usl - @mean) / (3 * @sigma)))
        SET @ppk = @cpk
    END
    INSERT INTO quality_advanced.process_capability
    (company_id, product_id, measurement_date, cpk, ppk, process_mean, process_sigma, is_capable)
    VALUES (@company_id, @product_id, CAST(GETUTCDATE() AS DATE), @cpk, @ppk, @mean, @sigma, CASE WHEN @cpk >= 1.33 THEN 1 ELSE 0 END)
    SET @cpk_id = SCOPE_IDENTITY()
END
GO

CREATE INDEX IX_spc_samples_company_product ON quality_advanced.spc_samples(company_id, product_id, sample_date)
CREATE INDEX IX_cpk_company_date ON quality_advanced.process_capability(company_id, measurement_date DESC)
CREATE INDEX IX_defect_company_date ON quality_advanced.defect_analysis(company_id, defect_date DESC)
GO

GRANT SELECT, INSERT ON quality_advanced.spc_samples TO [dome_iam]
GRANT SELECT, INSERT ON quality_advanced.process_capability TO [dome_iam]
GRANT SELECT, INSERT ON quality_advanced.defect_analysis TO [dome_iam]
GRANT EXECUTE ON quality_advanced.sp_calculate_cpk TO [dome_iam]
GO

INSERT INTO _schema_migration_history (migration_version, migration_name, applied_date)
VALUES (256, 'gap14_quality_control_advanced', GETUTCDATE())
GO
