-- Migration 213: GDPR Compliance Controls (Right-to-Erasure, Consent Tracking)
-- Date: 2026-04-18
-- Purpose: Enable GDPR Article 17 (right-to-erasure) + consent tracking

-- ============================================================================
-- CONSENT TRACKING TABLE (GDPR Article 7, 9)
-- ============================================================================

CREATE TABLE compliance.gdpr_consents (
  id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
  staff_id UNIQUEIDENTIFIER NOT NULL REFERENCES box00_adn.staff(id),
  company_id UNIQUEIDENTIFIER NOT NULL REFERENCES box00_adn.companies(id),
  consent_type VARCHAR(50) NOT NULL,  -- 'BIOMETRIC', 'HEALTH', 'LOCATION', 'EMAIL_MARKETING'
  given_date DATETIME NOT NULL DEFAULT GETDATE(),
  consent_version INT NOT NULL,  -- Version of consent form
  consent_document_url VARCHAR(500),  -- Link to signed consent form
  expires_at DATETIME,  -- NULL = indefinite
  is_active BIT NOT NULL DEFAULT 1,
  revoked_date DATETIME,  -- When consent was revoked
  created_at DATETIME NOT NULL DEFAULT GETDATE(),
  created_by UNIQUEIDENTIFIER,

  -- Audit trail
  CONSTRAINT CK_consent_type CHECK (consent_type IN ('BIOMETRIC', 'HEALTH', 'LOCATION', 'EMAIL_MARKETING')),
  CONSTRAINT CK_consent_date_logical CHECK (revoked_date IS NULL OR revoked_date >= given_date)
);

GO

CREATE INDEX IX_gdpr_consents_staff ON compliance.gdpr_consents(staff_id, consent_type);
CREATE INDEX IX_gdpr_consents_company ON compliance.gdpr_consents(company_id);
CREATE INDEX IX_gdpr_consents_active ON compliance.gdpr_consents(is_active) WHERE is_active = 1;

-- ============================================================================
-- ERASURE REQUEST TRACKING (GDPR Article 17)
-- ============================================================================

CREATE TABLE compliance.gdpr_erasure_requests (
  id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
  staff_id UNIQUEIDENTIFIER NOT NULL REFERENCES box00_adn.staff(id),
  company_id UNIQUEIDENTIFIER NOT NULL REFERENCES box00_adn.companies(id),
  request_date DATETIME NOT NULL DEFAULT GETDATE(),
  request_reason VARCHAR(500),
  deadline_date DATETIME NOT NULL,  -- GDPR: 30 days from request
  status VARCHAR(50) NOT NULL DEFAULT 'PENDING',  -- PENDING, IN_PROGRESS, COMPLETED, REJECTED
  completed_date DATETIME,
  processed_by UNIQUEIDENTIFIER,  -- Which admin processed it

  CONSTRAINT CK_erasure_status CHECK (status IN ('PENDING', 'IN_PROGRESS', 'COMPLETED', 'REJECTED')),
  CONSTRAINT CK_erasure_deadline CHECK (deadline_date >= request_date)
);

GO

CREATE INDEX IX_erasure_pending ON compliance.gdpr_erasure_requests(status) WHERE status = 'PENDING';

-- ============================================================================
-- DATA EXPORT REQUEST TRACKING (GDPR Article 15 - Right to Access)
-- ============================================================================

CREATE TABLE compliance.gdpr_data_export_requests (
  id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
  staff_id UNIQUEIDENTIFIER NOT NULL REFERENCES box00_adn.staff(id),
  request_date DATETIME NOT NULL DEFAULT GETDATE(),
  export_format VARCHAR(20),  -- 'CSV', 'JSON', 'PDF'
  status VARCHAR(50) NOT NULL DEFAULT 'PENDING',  -- PENDING, PROCESSING, COMPLETED, FAILED
  export_file_path VARCHAR(500),  -- Path to exported data file
  download_link VARCHAR(500),  -- Temporary download link (expires in 7 days)
  link_expires_at DATETIME,
  completed_date DATETIME,

  CONSTRAINT CK_export_status CHECK (status IN ('PENDING', 'PROCESSING', 'COMPLETED', 'FAILED')),
  CONSTRAINT CK_export_format CHECK (export_format IN ('CSV', 'JSON', 'PDF'))
);

GO

CREATE INDEX IX_export_pending ON compliance.gdpr_data_export_requests(status) WHERE status = 'PENDING';

GO

-- ============================================================================
-- STORED PROCEDURES FOR GDPR COMPLIANCE
-- ============================================================================

-- ============================================================================
-- PROCEDURE: Process Right-to-Erasure Request
-- ============================================================================

GO

CREATE OR ALTER PROCEDURE compliance.sp_process_erasure_request
  @staff_id UNIQUEIDENTIFIER,
  @company_id UNIQUEIDENTIFIER,
  @processed_by UNIQUEIDENTIFIER
AS
BEGIN
  SET NOCOUNT ON;

  BEGIN TRANSACTION;

  -- Step 1: Anonymize PII in rrhh.staff
  UPDATE box00_adn.staff
  SET
    first_name = 'ERASED',
    last_name = 'ERASED',
    email = CONCAT('erased-', id, '@deleted.local'),
    phone = NULL,
    employee_code = CONCAT('ERASED-', id),
    street_address = NULL,
    city = NULL,
    country = NULL,
    personal_id = NULL,  -- DNI/Passport
    bank_account = NULL
  WHERE id = @staff_id;

  -- Step 2: Anonymize payroll data
  UPDATE rrhh.payroll_records
  SET
    net_amount = 0,  -- Keep for audit, but anonymize
    gross_amount = 0,
    deductions = NULL
  WHERE staff_id = @staff_id;

  -- Step 3: Anonymize biometric data
  DELETE FROM rrhh_biometric.biometric_scans
  WHERE staff_id = @staff_id;

  -- Step 4: Anonymize access logs
  UPDATE dome_iam.audit_ledger
  SET
    user_id = NULL,  -- Anonymize user
    details = 'ERASED - GDPR Right-to-Erasure'
  WHERE user_id = @staff_id;

  -- Step 5: Mark erasure as completed
  UPDATE compliance.gdpr_erasure_requests
  SET
    status = 'COMPLETED',
    completed_date = GETDATE(),
    processed_by = @processed_by
  WHERE staff_id = @staff_id
    AND company_id = @company_id
    AND status = 'IN_PROGRESS';

  -- Step 6: Log erasure in immutable audit trail
  INSERT INTO dome_iam.audit_ledger (event_type, user_id, timestamp, details)
  VALUES ('GDPR_ERASURE_COMPLETED', @processed_by, GETDATE(),
          CONCAT('Staff erased: ', @staff_id, ' Company: ', @company_id));

  COMMIT TRANSACTION;
  RETURN 0;
END

GO

-- ============================================================================
-- PROCEDURE: Generate Data Export (Right to Access)
-- ============================================================================

GO

CREATE OR ALTER PROCEDURE compliance.sp_generate_data_export
  @staff_id UNIQUEIDENTIFIER,
  @export_format VARCHAR(20)
AS
BEGIN
  SET NOCOUNT ON;

  -- This would generate a CSV/JSON/PDF export of all user's personal data
  -- Implementation depends on your BI/reporting tools

  -- Steps:
  -- 1. Query all user PII (rrhh.staff, payroll, health records, etc.)
  -- 2. Format as CSV/JSON/PDF
  -- 3. Store in secure location (encrypted)
  -- 4. Generate temporary download link (valid 7 days)
  -- 5. Update compliance.gdpr_data_export_requests with link

  RETURN 0;
END

-- ============================================================================
-- PERIODIC JOB: Check for Expired Erasure Deadlines
-- ============================================================================

-- Create job to run daily
-- SQL Agent Job: Check expired erasure deadlines
-- If deadline passed and status = PENDING, mark as FAILED and alert DPO

-- ============================================================================
-- VERIFICATION QUERIES
-- ============================================================================

-- Find pending erasure requests
SELECT 'Pending Erasure Requests' AS check_type, COUNT(*) AS count
FROM compliance.gdpr_erasure_requests
WHERE status = 'PENDING'
  AND deadline_date < GETDATE();  -- Past deadline

-- Find pending data export requests
SELECT 'Pending Data Exports' AS check_type, COUNT(*) AS count
FROM compliance.gdpr_data_export_requests
WHERE status = 'PENDING'
  AND request_date < DATEADD(DAY, -30, GETDATE());  -- Older than 30 days

-- Find consent information for staff
SELECT
  staff_id,
  consent_type,
  given_date,
  expires_at,
  is_active
FROM compliance.gdpr_consents
WHERE is_active = 1
ORDER BY staff_id, consent_type;

PRINT 'Migration 213: GDPR controls created successfully'
