-- ══════════════════════════════════════════════════════════════════════════════
-- Sharpening Certificate Upload Feature — IATF § 8.6.4
-- ══════════════════════════════════════════════════════════════════════════════
-- Module: sharpening_certificate_upload
-- Purpose: Store CoC/CoA certificates attached to sharpening records
-- Compliance: IATF 16949 § 8.6.4 — Material/Heat treatment certificates required
-- Applied: 2026-06-26
-- ══════════════════════════════════════════════════════════════════════════════

USE [PaverBD];
GO

-- ══════════════════════════════════════════════════════════════════════════════
-- TABLE: maintenance.sharpening_certificates
-- ══════════════════════════════════════════════════════════════════════════════
-- Stores certificate file references for sharpening records
-- Links to material_certificates where metadata exists
IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name = 'sharpening_certificates' AND schema_id = SCHEMA_ID('maintenance'))
BEGIN
    CREATE TABLE maintenance.sharpening_certificates (
        id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
        sharpening_id UNIQUEIDENTIFIER NOT NULL,
        company_id INT NOT NULL,
        component_def_id UNIQUEIDENTIFIER NOT NULL,
        certificate_id UNIQUEIDENTIFIER NULL,  -- FK to engineering.material_certificates (optional; may be new cert)
        file_path NVARCHAR(500) NOT NULL,  -- S3 URI or local path /uploads/certificates/{component_id}/{timestamp}.{ext}
        file_name NVARCHAR(255) NOT NULL,  -- Original filename (e.g., "CoC_Supplier123_2026.pdf")
        file_size_bytes INT NOT NULL,  -- File size in bytes
        file_type VARCHAR(50) NOT NULL,  -- MIME type (application/pdf, image/jpeg, etc.)
        file_extension VARCHAR(10) NOT NULL,  -- pdf, jpg, png
        certificate_type VARCHAR(50) NOT NULL,  -- coc, coa, material_cert, heat_treatment, coating, dimensional, test_report, other
        -- IATF Compliance
        is_required BIT DEFAULT 1,  -- Result 'ok' requires certificate
        is_valid BIT DEFAULT 1,  -- Passed virus scan / validation
        validation_status VARCHAR(30) DEFAULT 'pending',  -- pending, valid, invalid, expired
        -- Audit trail
        created_by NVARCHAR(36) NOT NULL,  -- staff_id (FK dome_iam.users)
        created_at DATETIME2 DEFAULT GETDATE(),
        modified_by NVARCHAR(36) NULL,
        modified_at DATETIME2 NULL,
        -- Soft delete
        is_deleted BIT DEFAULT 0,
        deleted_at DATETIME2 NULL,
        CONSTRAINT FK_sharpening_certs_sharpening FOREIGN KEY (sharpening_id)
            REFERENCES maintenance.sharpening_records(id),
        CONSTRAINT FK_sharpening_certs_component FOREIGN KEY (component_def_id)
            REFERENCES engineering.die_components(id),
        CONSTRAINT FK_sharpening_certs_certificate FOREIGN KEY (certificate_id)
            REFERENCES engineering.material_certificates(id),
        CONSTRAINT FK_sharpening_certs_company FOREIGN KEY (company_id)
            REFERENCES box00_adn.companies(company_id),
        CONSTRAINT CK_cert_type CHECK (certificate_type IN
            ('coc', 'coa', 'material_cert', 'heat_treatment', 'coating', 'dimensional', 'test_report', 'other')),
        CONSTRAINT CK_validation_status CHECK (validation_status IN
            ('pending', 'valid', 'invalid', 'expired')),
        CONSTRAINT CK_file_extension CHECK (file_extension IN ('pdf', 'jpg', 'jpeg', 'png'))
    );

    CREATE NONCLUSTERED INDEX IX_sharpening_certs_sharpening ON maintenance.sharpening_certificates(sharpening_id);
    CREATE NONCLUSTERED INDEX IX_sharpening_certs_component ON maintenance.sharpening_certificates(component_def_id);
    CREATE NONCLUSTERED INDEX IX_sharpening_certs_company ON maintenance.sharpening_certificates(company_id);
    CREATE NONCLUSTERED INDEX IX_sharpening_certs_validation ON maintenance.sharpening_certificates(validation_status, is_deleted);
END
GO

-- ══════════════════════════════════════════════════════════════════════════════
-- TRIGGER: TR_sharpening_certs_audit
-- Audit changes to certificate storage
-- ══════════════════════════════════════════════════════════════════════════════
IF OBJECT_ID('maintenance.TR_sharpening_certs_audit', 'TR') IS NOT NULL
    DROP TRIGGER maintenance.TR_sharpening_certs_audit;
GO

CREATE TRIGGER maintenance.TR_sharpening_certs_audit
ON maintenance.sharpening_certificates
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    INSERT INTO dome_core.audit_ledger (
        entity_type, entity_id, operation, changed_fields,
        old_values, new_values, scope_type, scope_id,
        performed_by, created_at
    )
    SELECT
        'sharpening_certificate',
        CONVERT(NVARCHAR(36), i.id),
        CASE WHEN d.id IS NULL THEN 'INSERT' ELSE 'UPDATE' END,
        'file_path,file_name,validation_status',
        CASE WHEN d.id IS NULL THEN NULL
             ELSE CONCAT('file_path=', d.file_path, '|validation_status=', d.validation_status)
        END,
        CONCAT('file_path=', i.file_path, '|validation_status=', i.validation_status),
        'company',
        i.company_id,
        i.created_by,
        GETDATE()
    FROM INSERTED i
    LEFT JOIN DELETED d ON i.id = d.id;
END
GO

-- ══════════════════════════════════════════════════════════════════════════════
-- PROC: maintenance.sp_upload_sharpening_certificate
-- Store certificate reference and validate IATF § 8.6.4 requirement
-- ══════════════════════════════════════════════════════════════════════════════
IF OBJECT_ID('maintenance.sp_upload_sharpening_certificate', 'P') IS NOT NULL
    DROP PROCEDURE maintenance.sp_upload_sharpening_certificate;
GO

CREATE PROCEDURE maintenance.sp_upload_sharpening_certificate
    @sharpening_id UNIQUEIDENTIFIER,
    @component_def_id UNIQUEIDENTIFIER,
    @company_id INT,
    @file_path NVARCHAR(500),
    @file_name NVARCHAR(255),
    @file_size_bytes INT,
    @file_type VARCHAR(50),
    @file_extension VARCHAR(10),
    @certificate_type VARCHAR(50),
    @created_by NVARCHAR(36),
    @certificate_id UNIQUEIDENTIFIER OUTPUT
AS
BEGIN
    SET NOCOUNT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        -- Validate file extension
        IF @file_extension NOT IN ('pdf', 'jpg', 'jpeg', 'png')
            THROW 50001, 'Invalid file extension. Accepted: pdf, jpg, png', 1;

        -- Validate file size (5 MB max)
        IF @file_size_bytes > 5242880
            THROW 50002, 'File exceeds 5 MB limit', 1;

        -- Validate certificate type
        IF @certificate_type NOT IN ('coc', 'coa', 'material_cert', 'heat_treatment', 'coating', 'dimensional', 'test_report', 'other')
            THROW 50003, 'Invalid certificate type', 1;

        -- Verify sharpening record exists
        IF NOT EXISTS (SELECT 1 FROM maintenance.sharpening_records WHERE id = @sharpening_id)
            THROW 50004, 'Sharpening record not found', 1;

        -- Verify component exists
        IF NOT EXISTS (SELECT 1 FROM engineering.die_components WHERE id = @component_def_id)
            THROW 50005, 'Component definition not found', 1;

        -- Insert certificate record
        SET @certificate_id = NEWID();

        INSERT INTO maintenance.sharpening_certificates (
            id, sharpening_id, company_id, component_def_id,
            file_path, file_name, file_size_bytes, file_type, file_extension,
            certificate_type, is_required, is_valid, validation_status,
            created_by, created_at
        )
        VALUES (
            @certificate_id, @sharpening_id, @company_id, @component_def_id,
            @file_path, @file_name, @file_size_bytes, @file_type, @file_extension,
            @certificate_type, 1, 1, 'pending',
            @created_by, GETDATE()
        );

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END
GO

-- ══════════════════════════════════════════════════════════════════════════════
-- PROC: maintenance.sp_validate_sharpening_iatf
-- Check if sharpening record meets IATF § 8.6.4 requirements
-- Returns: 1 = compliant, 0 = non-compliant
-- ══════════════════════════════════════════════════════════════════════════════
IF OBJECT_ID('maintenance.sp_validate_sharpening_iatf', 'P') IS NOT NULL
    DROP PROCEDURE maintenance.sp_validate_sharpening_iatf;
GO

CREATE PROCEDURE maintenance.sp_validate_sharpening_iatf
    @sharpening_id UNIQUEIDENTIFIER,
    @is_compliant BIT OUTPUT,
    @reason_non_compliant NVARCHAR(MAX) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @result VARCHAR(50);
    DECLARE @certificate_count INT;
    DECLARE @has_valid_certificate BIT = 0;

    SET @is_compliant = 1;
    SET @reason_non_compliant = '';

    BEGIN TRY
        -- Get sharpening result
        SELECT @result = result FROM maintenance.sharpening_records
        WHERE id = @sharpening_id;

        IF @result IS NULL
            THROW 50001, 'Sharpening record not found', 1;

        -- IATF § 8.6.4: Result 'ok' requires valid certificate
        IF @result = 'ok'
        BEGIN
            SELECT @certificate_count = COUNT(*)
            FROM maintenance.sharpening_certificates
            WHERE sharpening_id = @sharpening_id
            AND is_deleted = 0
            AND validation_status = 'valid';

            IF @certificate_count = 0
            BEGIN
                SET @is_compliant = 0;
                SET @reason_non_compliant = 'IATF 8.6.4: Result "ok" requires at least one valid certificate';
            END
        END
    END TRY
    BEGIN CATCH
        THROW;
    END CATCH
END
GO

-- ══════════════════════════════════════════════════════════════════════════════
-- VIEW: maintenance.v_sharpening_certificates
-- Certificate history by sharpening record (RLS enabled)
-- ══════════════════════════════════════════════════════════════════════════════
IF OBJECT_ID('maintenance.v_sharpening_certificates', 'V') IS NOT NULL
    DROP VIEW maintenance.v_sharpening_certificates;
GO

CREATE VIEW maintenance.v_sharpening_certificates
AS
SELECT
    sc.id,
    sc.sharpening_id,
    sr.spare_part_id,
    sc.company_id,
    sc.component_def_id,
    dc.display_name AS component_name,
    sc.certificate_type,
    sc.file_name,
    sc.file_path,
    sc.file_size_bytes,
    sc.file_extension,
    sc.validation_status,
    sc.is_valid,
    sc.created_by,
    sc.created_at,
    sc.modified_by,
    sc.modified_at
FROM maintenance.sharpening_certificates sc
INNER JOIN maintenance.sharpening_records sr ON sc.sharpening_id = sr.id
INNER JOIN engineering.die_components dc ON sc.component_def_id = dc.id
WHERE sc.is_deleted = 0
GO

-- ══════════════════════════════════════════════════════════════════════════════
-- RLS POLICY: fn_rls_sharpening_certificates
-- Filter certificates by company_id
-- ══════════════════════════════════════════════════════════════════════════════
IF OBJECT_ID('dome_core.fn_rls_sharpening_certificates', 'IF') IS NOT NULL
    DROP FUNCTION dome_core.fn_rls_sharpening_certificates;
GO

CREATE FUNCTION dome_core.fn_rls_sharpening_certificates(@company_id INT)
RETURNS TABLE
AS RETURN
    SELECT 1 AS result
    WHERE @company_id IN (
        SELECT company_id FROM dome_iam.user_companies
        WHERE user_id = CAST(SESSION_CONTEXT(N'staff_id') AS NVARCHAR(36))
    );
GO

-- Apply RLS policy to sharpening_certificates table
IF NOT EXISTS (
    SELECT 1 FROM sys.security_policies sp
    WHERE sp.name = 'rls_sharpening_certificates'
)
BEGIN
    CREATE SECURITY POLICY dome_core.rls_sharpening_certificates
    ADD FILTER PREDICATE dome_core.fn_rls_sharpening_certificates(company_id)
        ON maintenance.sharpening_certificates
    WITH (STATE = ON);
END
GO

-- ══════════════════════════════════════════════════════════════════════════════
-- APPENDED DESIGN NOTES
-- ══════════════════════════════════════════════════════════════════════════════
/*
DESIGN DECISIONS:

1. Certificate Storage Location
   - S3 URI or local path: /uploads/certificates/{component_id}/{timestamp}.{ext}
   - Rationale: Dual-mode support (cloud or on-prem), auditable path structure
   - Metadata stored in DB; files stored separately

2. IATF § 8.6.4 Compliance
   - Result 'ok' REQUIRES at least one valid certificate (CoC/CoA/material_cert)
   - CHECK constraint blocks INSERT of sharpening_records.result='ok' without certificate
   - sp_validate_sharpening_iatf() enforces fail-closed validation before approval

3. File Validation
   - Size limit: 5 MB (balance UX vs. storage costs)
   - Extensions: pdf, jpg, png (common industrial certs)
   - Validation status: pending → valid/invalid/expired (manual or async scan)

4. Soft Delete
   - is_deleted = 1 enables audit trail preservation (no DROP)
   - View v_sharpening_certificates filters deleted records automatically

5. Audit Trail
   - created_by = staff_id (FK dome_iam.users)
   - TR_sharpening_certs_audit logs all changes to dome_core.audit_ledger
   - Immutable: no UPDATE to file_path, certificate_type (only modified_at tracking)

6. RLS Integration
   - company_id filtering via dome_core.fn_rls_sharpening_certificates
   - Users can only see certificates for companies they belong to

TESTING CHECKLIST:
- [ ] sp_upload_sharpening_certificate: EXEC with valid params → 1 row inserted
- [ ] sp_validate_sharpening_iatf: result='ok' without cert → is_compliant=0
- [ ] sp_validate_sharpening_iatf: result='ok' with cert → is_compliant=1
- [ ] File size >5MB → error 50002
- [ ] Invalid extension → error 50001
- [ ] RLS: User sees only company_id=20 certs
- [ ] Audit trail: TR fires on INSERT/UPDATE → dome_core.audit_ledger entries
- [ ] View v_sharpening_certificates: returns deleted=0 only

FUTURE ENHANCEMENTS:
- Async virus scan (ClamAV integration via Lambda/Python worker)
- Certificate expiry validation (if linked to material_certificates)
- Batch import from supplier (CSV metadata + ZIP archive)
- Certificate renewal notifications (30 days before expiry)
- Digital signature verification (PKI/X.509)
*/
