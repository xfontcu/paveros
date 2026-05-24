IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'hr_management')
BEGIN EXEC sp_executesql N'CREATE SCHEMA hr_management' END
GO

CREATE TABLE hr_management.shift_schedule (
    schedule_id INT IDENTITY(1,1) PRIMARY KEY,
    company_id UNIQUEIDENTIFIER NOT NULL,
    employee_id VARCHAR(100) NOT NULL,
    shift_date DATE NOT NULL,
    shift_start DATETIME2 NOT NULL,
    shift_end DATETIME2 NOT NULL,
    shift_type VARCHAR(50) DEFAULT 'NORMAL',
    created_date DATETIME2 DEFAULT GETUTCDATE(),
    CONSTRAINT FK_schedule_company FOREIGN KEY (company_id) REFERENCES org.companies(company_id)
)
GO

CREATE TABLE hr_management.payroll_records (
    payroll_id INT IDENTITY(1,1) PRIMARY KEY,
    company_id UNIQUEIDENTIFIER NOT NULL,
    employee_id VARCHAR(100) NOT NULL,
    payroll_date DATE NOT NULL,
    base_salary DECIMAL(12,2) NOT NULL,
    overtime_hours DECIMAL(10,2) DEFAULT 0,
    overtime_amount DECIMAL(12,2) DEFAULT 0,
    deductions DECIMAL(12,2) DEFAULT 0,
    net_pay DECIMAL(12,2) NOT NULL,
    created_date DATETIME2 DEFAULT GETUTCDATE(),
    CONSTRAINT FK_payroll_company FOREIGN KEY (company_id) REFERENCES org.companies(company_id)
)
GO

CREATE PROCEDURE hr_management.sp_process_payroll
    @company_id UNIQUEIDENTIFIER,
    @employee_id VARCHAR(100),
    @payroll_date DATE,
    @payroll_id INT OUTPUT
AS
BEGIN
    DECLARE @base DECIMAL(12,2), @overtime DECIMAL(12,2), @net DECIMAL(12,2)
    SET @base = 2500.00
    SET @overtime = (SELECT SUM(DATEDIFF(HOUR, shift_start, shift_end)) * 50 FROM hr_management.shift_schedule WHERE employee_id = @employee_id AND CAST(shift_date AS DATE) = @payroll_date)
    SET @net = @base + ISNULL(@overtime, 0) - 500
    INSERT INTO hr_management.payroll_records (company_id, employee_id, payroll_date, base_salary, overtime_amount, deductions, net_pay)
    VALUES (@company_id, @employee_id, @payroll_date, @base, ISNULL(@overtime, 0), 500, @net)
    SET @payroll_id = SCOPE_IDENTITY()
END
GO

CREATE INDEX IX_shift_schedule_company_date ON hr_management.shift_schedule(company_id, shift_date)
CREATE INDEX IX_payroll_company_employee ON hr_management.payroll_records(company_id, employee_id, payroll_date DESC)
GO

GRANT SELECT, INSERT ON hr_management.shift_schedule TO [dome_iam]
GRANT SELECT, INSERT ON hr_management.payroll_records TO [dome_iam]
GRANT EXECUTE ON hr_management.sp_process_payroll TO [dome_iam]
GO

INSERT INTO _schema_migration_history (migration_version, migration_name, applied_date)
VALUES (258, 'gap16_hr_management', GETUTCDATE())
GO
