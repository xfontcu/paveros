IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'knowledge_mgmt')
BEGIN EXEC sp_executesql N'CREATE SCHEMA knowledge_mgmt' END
GO

CREATE TABLE knowledge_mgmt.documents (
    doc_id INT IDENTITY(1,1) PRIMARY KEY,
    company_id UNIQUEIDENTIFIER NOT NULL,
    doc_title VARCHAR(255) NOT NULL,
    doc_content NVARCHAR(MAX) NOT NULL,
    doc_category VARCHAR(100) NOT NULL,
    created_by VARCHAR(100) NOT NULL,
    created_date DATETIME2 DEFAULT GETUTCDATE(),
    updated_date DATETIME2 DEFAULT GETUTCDATE(),
    CONSTRAINT FK_docs_company FOREIGN KEY (company_id) REFERENCES org.companies(company_id)
)
GO

CREATE TABLE knowledge_mgmt.lessons_learned (
    lesson_id INT IDENTITY(1,1) PRIMARY KEY,
    company_id UNIQUEIDENTIFIER NOT NULL,
    incident_date DATE NOT NULL,
    incident_description NVARCHAR(2000) NOT NULL,
    lesson VARCHAR(1000) NOT NULL,
    action_items NVARCHAR(2000) NULL,
    created_date DATETIME2 DEFAULT GETUTCDATE(),
    CONSTRAINT FK_lessons_company FOREIGN KEY (company_id) REFERENCES org.companies(company_id)
)
GO

CREATE PROCEDURE knowledge_mgmt.sp_archive_document
    @doc_id INT,
    @company_id UNIQUEIDENTIFIER
AS
BEGIN
    UPDATE knowledge_mgmt.documents SET updated_date = GETUTCDATE() WHERE doc_id = @doc_id AND company_id = @company_id
    INSERT INTO compliance.audit_ledger (company_id, table_name, operation_type, record_id, user_id)
    VALUES (@company_id, 'documents', 'UPDATE', @doc_id, SYSTEM_USER)
END
GO

CREATE INDEX IX_documents_company_category ON knowledge_mgmt.documents(company_id, doc_category)
CREATE INDEX IX_lessons_company_date ON knowledge_mgmt.lessons_learned(company_id, incident_date DESC)
GO

GRANT SELECT, INSERT, UPDATE ON knowledge_mgmt.documents TO [dome_iam]
GRANT SELECT, INSERT ON knowledge_mgmt.lessons_learned TO [dome_iam]
GRANT EXECUTE ON knowledge_mgmt.sp_archive_document TO [dome_iam]
GO

INSERT INTO _schema_migration_history (migration_version, migration_name, applied_date)
VALUES (259, 'gap17_knowledge_management', GETUTCDATE())
GO
