-- Migration 173: File Submissions + IA Analysis Tasks
-- 2026-04-15

BEGIN TRANSACTION;

CREATE TABLE maintenance.file_submissions (
  id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWSEQUENTIALID(),
  company_id UNIQUEIDENTIFIER NOT NULL,
  upload_attempt_id NVARCHAR(36) NOT NULL UNIQUE,
  original_filename NVARCHAR(500) NOT NULL,
  mime_type NVARCHAR(100),
  file_size_bytes BIGINT,
  file_hash_sha256 VARCHAR(64),

  die_id UNIQUEIDENTIFIER NULL,
  die_code NVARCHAR(20),
  document_type NVARCHAR(100),
  entity_type NVARCHAR(100),
  entity_id UNIQUEIDENTIFIER NULL,
  work_order_id UNIQUEIDENTIFIER NULL,

  suggested_filename NVARCHAR(500),
  suggested_at DATETIME2,
  suggested_by_user_id UNIQUEIDENTIFIER,

  approved_filename NVARCHAR(500) NULL,
  approved_at DATETIME2 NULL,
  approved_by_user_id UNIQUEIDENTIFIER NULL,
  approval_status NVARCHAR(20) DEFAULT 'PENDING',
  rejection_reason NVARCHAR(500) NULL,

  temporary_file_path NVARCHAR(1000),
  final_file_path NVARCHAR(1000) NULL,

  created_at DATETIME2 DEFAULT GETDATE(),
  updated_at DATETIME2 DEFAULT GETDATE(),

  CONSTRAINT FK_file_submissions_company FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id),
  CONSTRAINT FK_file_submissions_die FOREIGN KEY (die_id) REFERENCES engineering.dies(id),
  CONSTRAINT FK_file_submissions_uploader FOREIGN KEY (suggested_by_user_id) REFERENCES box00_adn.staff(id),
  CONSTRAINT FK_file_submissions_approver FOREIGN KEY (approved_by_user_id) REFERENCES box00_adn.staff(id),
  CONSTRAINT CK_file_submissions_size CHECK (file_size_bytes > 0 AND file_size_bytes <= 536870912),
  CONSTRAINT CK_file_submissions_status CHECK (approval_status IN ('PENDING', 'APPROVED', 'REJECTED'))
);

CREATE INDEX IX_file_submissions_status ON maintenance.file_submissions(approval_status, company_id);
CREATE INDEX IX_file_submissions_die ON maintenance.file_submissions(die_id);
CREATE INDEX IX_file_submissions_entity ON maintenance.file_submissions(entity_type, entity_id);

CREATE TABLE ai.document_analysis_tasks (
  id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWSEQUENTIALID(),
  company_id UNIQUEIDENTIFIER NOT NULL,
  document_id UNIQUEIDENTIFIER NOT NULL,

  requested_model NVARCHAR(50),
  status NVARCHAR(20) DEFAULT 'PENDING',

  analysis_result NVARCHAR(MAX) NULL,
  confidence_score DECIMAL(5, 2) NULL,
  error_message NVARCHAR(500) NULL,

  requested_by_user_id UNIQUEIDENTIFIER,
  analyzed_at DATETIME2 NULL,
  completed_at DATETIME2 NULL,
  processing_time_ms INT NULL,

  created_at DATETIME2 DEFAULT GETDATE(),
  updated_at DATETIME2 DEFAULT GETDATE(),

  CONSTRAINT FK_analysis_company FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id),
  CONSTRAINT FK_analysis_document FOREIGN KEY (document_id) REFERENCES maintenance.documents(id),
  CONSTRAINT FK_analysis_user FOREIGN KEY (requested_by_user_id) REFERENCES box00_adn.staff(id),
  CONSTRAINT CK_analysis_status CHECK (status IN ('PENDING', 'ANALYZING', 'COMPLETED', 'ERROR')),
  CONSTRAINT CK_analysis_model CHECK (requested_model IN ('7b', '32b', 'vision', 'all'))
);

CREATE INDEX IX_analysis_status ON ai.document_analysis_tasks(status, company_id);
CREATE INDEX IX_analysis_document ON ai.document_analysis_tasks(document_id);

ALTER TABLE maintenance.documents ADD file_submission_id UNIQUEIDENTIFIER NULL;
ALTER TABLE maintenance.documents ADD CONSTRAINT FK_documents_file_submission FOREIGN KEY (file_submission_id) REFERENCES maintenance.file_submissions(id);

COMMIT TRANSACTION;
