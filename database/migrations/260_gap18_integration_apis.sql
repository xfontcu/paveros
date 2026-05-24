IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'integration_api')
BEGIN EXEC sp_executesql N'CREATE SCHEMA integration_api' END
GO

CREATE TABLE integration_api.event_log (
    event_id INT IDENTITY(1,1) PRIMARY KEY,
    company_id UNIQUEIDENTIFIER NOT NULL,
    event_type VARCHAR(100) NOT NULL,
    event_data NVARCHAR(MAX) NOT NULL,
    source_system VARCHAR(100) NOT NULL,
    created_date DATETIME2 DEFAULT GETUTCDATE(),
    processed_date DATETIME2 NULL,
    CONSTRAINT FK_events_company FOREIGN KEY (company_id) REFERENCES org.companies(company_id)
)
GO

CREATE TABLE integration_api.webhooks (
    webhook_id INT IDENTITY(1,1) PRIMARY KEY,
    company_id UNIQUEIDENTIFIER NOT NULL,
    webhook_url VARCHAR(500) NOT NULL,
    event_trigger VARCHAR(100) NOT NULL,
    is_active BIT DEFAULT 1,
    retry_count INT DEFAULT 0,
    last_called DATETIME2 NULL,
    created_date DATETIME2 DEFAULT GETUTCDATE(),
    CONSTRAINT FK_webhooks_company FOREIGN KEY (company_id) REFERENCES org.companies(company_id)
)
GO

CREATE PROCEDURE integration_api.sp_log_event
    @company_id UNIQUEIDENTIFIER,
    @event_type VARCHAR(100),
    @event_data NVARCHAR(MAX),
    @source_system VARCHAR(100),
    @event_id INT OUTPUT
AS
BEGIN
    INSERT INTO integration_api.event_log (company_id, event_type, event_data, source_system)
    VALUES (@company_id, @event_type, @event_data, @source_system)
    SET @event_id = SCOPE_IDENTITY()
    INSERT INTO compliance.audit_ledger (company_id, table_name, operation_type, record_id, user_id)
    VALUES (@company_id, 'event_log', 'INSERT', @event_id, SYSTEM_USER)
END
GO

CREATE PROCEDURE integration_api.sp_trigger_webhooks
    @company_id UNIQUEIDENTIFIER,
    @event_type VARCHAR(100)
AS
BEGIN
    UPDATE integration_api.webhooks SET last_called = GETUTCDATE()
    WHERE company_id = @company_id AND event_trigger = @event_type AND is_active = 1
END
GO

CREATE INDEX IX_event_log_company_type ON integration_api.event_log(company_id, event_type, created_date DESC)
CREATE INDEX IX_webhooks_company_active ON integration_api.webhooks(company_id, is_active, event_trigger)
GO

GRANT SELECT, INSERT ON integration_api.event_log TO [dome_iam]
GRANT SELECT, INSERT, UPDATE ON integration_api.webhooks TO [dome_iam]
GRANT EXECUTE ON integration_api.sp_log_event TO [dome_iam]
GRANT EXECUTE ON integration_api.sp_trigger_webhooks TO [dome_iam]
GO

INSERT INTO _schema_migration_history (migration_version, migration_name, applied_date)
VALUES (260, 'gap18_integration_apis', GETUTCDATE())
GO
