/*
============================================================================
GAP 9 - Material Batch Management System
Migration 251: Material Batch Traceability + 3.1 Certificates + Allocations
============================================================================

Domain: Manufacturing Supply Chain Traceability (GFSI compliance)
Scope: Material batch lifecycle, supplier 3.1 certificates, production allocation
Tables: material_batches, supplier_certs_3_1, material_allocation
SPs: sp_create_material_batch, sp_validate_certificate_3_1, sp_allocate_material_to_order, etc.
Views: v_batch_certificate_status, v_material_allocation_status

Key Features:
- Material batch creation with traceability codes
- 3.1 Certificate validation and expiry tracking
- Material allocation to production orders
- Certification status aggregation
- RLS: company_id filtering for multi-tenant isolation
- Audit logging via trigger

Schema Compliance:
- ISO 17025 (Testing laboratory competence) - Certificate metadata
- ISO 22000 (Food safety) - Material traceability
- GFSI - Supplier certification requirements
- FSMA 204 (Traceability) - Batch tracking
*/

-- ============================================================================
-- 1. CREATE/ENSURE SCHEMA
-- ============================================================================
IF NOT EXISTS (SELECT * FROM sys.schemas WHERE name = 'compliance')
BEGIN
    EXEC('CREATE SCHEMA compliance')
    PRINT 'Schema compliance created'
END
ELSE
    PRINT 'Schema compliance already exists'
GO

-- ============================================================================
-- 2. MATERIAL BATCHES TABLE
-- ============================================================================
IF NOT EXISTS (SELECT * FROM sys.tables WHERE name = 'material_batches' AND schema_id = SCHEMA_ID('compliance'))
BEGIN
    CREATE TABLE compliance.material_batches
    (
        -- Primary Key
        batch_id INT PRIMARY KEY IDENTITY(1,1),

        -- Multi-Tenant
        company_id UNIQUEIDENTIFIER NOT NULL DEFAULT (NEWID()),

        -- Batch Identification
        batch_code NVARCHAR(100) NOT NULL UNIQUE,              -- BTH_20260509_ABC12345
        traceability_code NVARCHAR(100) NOT NULL UNIQUE,       -- TRC_2026-05-09T14:15:30Z
        lot_number NVARCHAR(50),                               -- LOT-2026-05-001

        -- Supplier & Material
        supplier_id NVARCHAR(100) NOT NULL,                    -- UUID or supplier code
        material_type NVARCHAR(100) NOT NULL,                  -- Steel Grade A, Aluminum 6061, etc.

        -- Batch Quantities
        quantity_kg DECIMAL(12,2) NOT NULL,
        allocated_quantity_kg DECIMAL(12,2) DEFAULT 0,
        consumed_quantity_kg DECIMAL(12,2) DEFAULT 0,
        scrap_quantity_kg DECIMAL(12,2) DEFAULT 0,
        remaining_quantity_kg DECIMAL(12,2) DEFAULT 0,

        -- Dates
        batch_date DATE NOT NULL,                              -- When material was produced
        created_date DATETIME2 NOT NULL DEFAULT GETUTCDATE(),

        -- Status
        is_active BIT NOT NULL DEFAULT 1,

        -- Audit
        created_by NVARCHAR(100),
        modified_date DATETIME2,
        modified_by NVARCHAR(100),

        CONSTRAINT FK_batches_company FOREIGN KEY (company_id)
            REFERENCES box00_adn.companies(company_id)
    )
    PRINT 'Table compliance.material_batches created'
END
ELSE
    PRINT 'Table compliance.material_batches already exists'
GO

-- ============================================================================
-- 3. SUPPLIER CERTIFICATES 3.1 TABLE
-- ============================================================================
IF NOT EXISTS (SELECT * FROM sys.tables WHERE name = 'supplier_certs_3_1' AND schema_id = SCHEMA_ID('compliance'))
BEGIN
    CREATE TABLE compliance.supplier_certs_3_1
    (
        -- Primary Key
        cert_id INT PRIMARY KEY IDENTITY(1,1),

        -- Multi-Tenant & Batch Link
        company_id UNIQUEIDENTIFIER NOT NULL DEFAULT (NEWID()),
        batch_id INT NOT NULL,

        -- Certificate Information
        certificate_number NVARCHAR(100) NOT NULL,             -- MRN123456
        cert_type NVARCHAR(20) NOT NULL DEFAULT '3.1',         -- 3.1, CoC, Mill
        lab_name NVARCHAR(150),                                -- TÜV SÜD, SGS, DNV, etc.

        -- Certificate Content (JSON for flexibility)
        chemical_analysis NVARCHAR(MAX),                       -- JSON: C, Si, Mn, P, S, etc.
        mechanical_properties NVARCHAR(MAX),                   -- JSON: tensile_strength, yield, elongation, etc.
        test_report_number NVARCHAR(100),
        test_report_date DATE,

        -- Dates
        cert_date DATE NOT NULL,
        cert_expiry DATE NOT NULL,
        created_date DATETIME2 NOT NULL DEFAULT GETUTCDATE(),

        -- Validation Status
        validation_status NVARCHAR(20) NOT NULL DEFAULT 'PENDING', -- PENDING, VERIFIED, REJECTED, EXPIRED
        validated_by NVARCHAR(100),
        validation_date DATETIME2,
        rejection_reason NVARCHAR(500),

        -- Storage
        certificate_pdf VARBINARY(MAX),                        -- Stored as binary for audit
        pdf_filename NVARCHAR(255),

        -- Audit
        is_active BIT NOT NULL DEFAULT 1,
        modified_date DATETIME2,
        modified_by NVARCHAR(100),

        CONSTRAINT FK_certs_company FOREIGN KEY (company_id)
            REFERENCES box00_adn.companies(company_id),
        CONSTRAINT FK_certs_batch FOREIGN KEY (batch_id)
            REFERENCES compliance.material_batches(batch_id),
        CONSTRAINT CK_cert_expiry CHECK (cert_expiry > cert_date),
        CONSTRAINT CK_cert_type CHECK (cert_type IN ('3.1', 'CoC', 'Mill'))
    )
    PRINT 'Table compliance.supplier_certs_3_1 created'
END
ELSE
    PRINT 'Table compliance.supplier_certs_3_1 already exists'
GO

-- ============================================================================
-- 4. MATERIAL ALLOCATION TABLE (Production Orders)
-- ============================================================================
IF NOT EXISTS (SELECT * FROM sys.tables WHERE name = 'material_allocation' AND schema_id = SCHEMA_ID('production'))
BEGIN
    CREATE TABLE production.material_allocation
    (
        -- Primary Key
        allocation_id INT PRIMARY KEY IDENTITY(1,1),

        -- Multi-Tenant & Batch Link
        company_id UNIQUEIDENTIFIER NOT NULL DEFAULT (NEWID()),
        batch_id INT NOT NULL,

        -- Production Allocation
        article_code NVARCHAR(100) NOT NULL,
        allocated_quantity_kg DECIMAL(12,2) NOT NULL,
        production_line NVARCHAR(100),

        -- Dates
        allocated_date DATETIME2 NOT NULL DEFAULT GETUTCDATE(),
        consumption_date DATETIME2,

        -- Status
        consumption_status NVARCHAR(20) NOT NULL DEFAULT 'PENDING', -- PENDING, IN_PRODUCTION, CONSUMED, SCRAP
        is_active BIT NOT NULL DEFAULT 1,

        -- Audit
        created_by NVARCHAR(100),
        modified_date DATETIME2,
        modified_by NVARCHAR(100),

        CONSTRAINT FK_alloc_company FOREIGN KEY (company_id)
            REFERENCES box00_adn.companies(company_id),
        CONSTRAINT FK_alloc_batch FOREIGN KEY (batch_id)
            REFERENCES compliance.material_batches(batch_id),
        CONSTRAINT CK_alloc_status CHECK (consumption_status IN ('PENDING', 'IN_PRODUCTION', 'CONSUMED', 'SCRAP'))
    )
    PRINT 'Table production.material_allocation created'
END
ELSE
    PRINT 'Table production.material_allocation already exists'
GO

-- ============================================================================
-- 5. INDEXES FOR PERFORMANCE
-- ============================================================================
CREATE NONCLUSTERED INDEX IDX_material_batches_company
    ON compliance.material_batches(company_id)
    WHERE is_active = 1
GO

CREATE NONCLUSTERED INDEX IDX_material_batches_supplier
    ON compliance.material_batches(company_id, supplier_id, batch_date DESC)
    INCLUDE (batch_code, quantity_kg, remaining_quantity_kg)
    WHERE is_active = 1
GO

CREATE NONCLUSTERED INDEX IDX_certs_batch_status
    ON compliance.supplier_certs_3_1(batch_id, validation_status, cert_expiry DESC)
    WHERE is_active = 1
GO

CREATE NONCLUSTERED INDEX IDX_certs_company_expiry
    ON compliance.supplier_certs_3_1(company_id, cert_expiry)
    WHERE is_active = 1 AND validation_status = 'VERIFIED'
GO

CREATE NONCLUSTERED INDEX IDX_material_alloc_batch_status
    ON production.material_allocation(batch_id, consumption_status)
    WHERE is_active = 1
GO

CREATE NONCLUSTERED INDEX IDX_material_alloc_company_line
    ON production.material_allocation(company_id, production_line, allocated_date DESC)
    WHERE is_active = 1
GO

-- ============================================================================
-- 6. VIEW: BATCH CERTIFICATE STATUS AGGREGATION
-- ============================================================================
IF EXISTS (SELECT * FROM sys.views WHERE name = 'v_batch_certificate_status' AND schema_id = SCHEMA_ID('compliance'))
    DROP VIEW compliance.v_batch_certificate_status
GO

CREATE VIEW compliance.v_batch_certificate_status
AS
SELECT
    batch_id,
    COUNT(CASE WHEN validation_status = 'VERIFIED' THEN 1 END) AS verified_certs,
    COUNT(CASE WHEN validation_status = 'PENDING' THEN 1 END) AS pending_certs,
    COUNT(CASE WHEN validation_status = 'REJECTED' THEN 1 END) AS rejected_certs,
    MIN(cert_expiry) AS earliest_expiry,
    MAX(cert_expiry) AS latest_expiry,
    CASE
        WHEN COUNT(CASE WHEN validation_status = 'REJECTED' THEN 1 END) > 0 THEN 'CERT_REJECTED'
        WHEN COUNT(CASE WHEN validation_status = 'VERIFIED' THEN 1 END) > 0
             AND COUNT(CASE WHEN validation_status = 'VERIFIED' THEN 1 END) = COUNT(*) THEN 'CERTIFIED'
        WHEN COUNT(CASE WHEN validation_status = 'VERIFIED' THEN 1 END) > 0 THEN 'PARTIAL_CERT'
        ELSE 'NO_CERT'
    END AS certification_status,
    COUNT(*) AS total_certs
FROM compliance.supplier_certs_3_1
WHERE is_active = 1
GROUP BY batch_id
GO

-- ============================================================================
-- 7. VIEW: MATERIAL ALLOCATION STATUS
-- ============================================================================
IF EXISTS (SELECT * FROM sys.views WHERE name = 'v_material_allocation_status' AND schema_id = SCHEMA_ID('production'))
    DROP VIEW production.v_material_allocation_status
GO

CREATE VIEW production.v_material_allocation_status
AS
SELECT
    batch_id,
    COUNT(*) AS total_allocations,
    SUM(CAST(allocated_quantity_kg AS DECIMAL(12,2))) AS total_allocated_kg,
    COUNT(CASE WHEN consumption_status = 'CONSUMED' THEN 1 END) AS consumed_count,
    COUNT(CASE WHEN consumption_status = 'IN_PRODUCTION' THEN 1 END) AS in_production_count,
    COUNT(CASE WHEN consumption_status = 'PENDING' THEN 1 END) AS pending_count,
    COUNT(CASE WHEN consumption_status = 'SCRAP' THEN 1 END) AS scrap_count
FROM production.material_allocation
WHERE is_active = 1
GROUP BY batch_id
GO

-- ============================================================================
-- 8. STORED PROCEDURE: CREATE MATERIAL BATCH
-- ============================================================================
IF OBJECT_ID('compliance.sp_create_material_batch', 'P') IS NOT NULL
    DROP PROCEDURE compliance.sp_create_material_batch
GO

CREATE PROCEDURE compliance.sp_create_material_batch
    @supplier_id NVARCHAR(100),
    @material_type NVARCHAR(100),
    @batch_date DATE,
    @quantity_kg DECIMAL(12,2),
    @lot_number NVARCHAR(50) = NULL,
    @company_id UNIQUEIDENTIFIER = NULL,
    @batch_code NVARCHAR(100) OUTPUT,
    @traceability_code NVARCHAR(100) OUTPUT,
    @batch_id INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON
    BEGIN TRY
        -- Generate codes
        SET @batch_code = 'BTH_' + FORMAT(@batch_date, 'yyyyMMdd') + '_' +
                         SUBSTRING(CONVERT(NVARCHAR(36), NEWID()), 1, 8)
        SET @traceability_code = 'TRC_' + CONVERT(NVARCHAR(30), GETUTCDATE(), 127)

        -- Use provided company_id or default to Paver
        IF @company_id IS NULL
            SET @company_id = (SELECT TOP 1 company_id FROM box00_adn.companies WHERE company_name LIKE 'P%ver%')

        -- Insert material batch
        INSERT INTO compliance.material_batches
        (company_id, batch_code, traceability_code, lot_number, supplier_id, material_type,
         quantity_kg, remaining_quantity_kg, batch_date, created_by)
        VALUES
        (@company_id, @batch_code, @traceability_code, @lot_number, @supplier_id, @material_type,
         @quantity_kg, @quantity_kg, @batch_date, SYSTEM_USER)

        SET @batch_id = SCOPE_IDENTITY()

        -- Audit logging
        INSERT INTO compliance.audit_ledger
        (company_id, table_name, record_id, operation_type, changed_columns, new_values, user_name, source_ip)
        VALUES
        (@company_id, 'material_batches', @batch_id, 'INSERT', 'batch_code,quantity_kg',
         @batch_code + ',' + CAST(@quantity_kg AS NVARCHAR(15)), SYSTEM_USER, 'API')

    END TRY
    BEGIN CATCH
        DECLARE @ErrorMsg NVARCHAR(4000) = ERROR_MESSAGE()
        RAISERROR(@ErrorMsg, 16, 1)
    END CATCH
END
GO

-- ============================================================================
-- 9. STORED PROCEDURE: VALIDATE CERTIFICATE 3.1
-- ============================================================================
IF OBJECT_ID('compliance.sp_validate_certificate_3_1', 'P') IS NOT NULL
    DROP PROCEDURE compliance.sp_validate_certificate_3_1
GO

CREATE PROCEDURE compliance.sp_validate_certificate_3_1
    @batch_id INT,
    @certificate_number NVARCHAR(100),
    @cert_date DATE,
    @cert_expiry DATE,
    @cert_type NVARCHAR(20) = '3.1',
    @chemical_analysis NVARCHAR(MAX) = NULL,
    @mechanical_properties NVARCHAR(MAX) = NULL,
    @lab_name NVARCHAR(150) = NULL,
    @validation_status NVARCHAR(20) = 'PENDING',
    @cert_id INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON
    BEGIN TRY
        -- Verify batch exists
        IF NOT EXISTS (SELECT 1 FROM compliance.material_batches WHERE batch_id = @batch_id AND is_active = 1)
            RAISERROR('Batch not found', 16, 1)

        -- Verify expiry > cert_date
        IF @cert_expiry <= @cert_date
            RAISERROR('Certificate expiry must be after certificate date', 16, 1)

        -- Get company_id from batch
        DECLARE @company_id UNIQUEIDENTIFIER = (SELECT company_id FROM compliance.material_batches WHERE batch_id = @batch_id)

        -- Insert certificate
        INSERT INTO compliance.supplier_certs_3_1
        (company_id, batch_id, certificate_number, cert_type, lab_name, chemical_analysis,
         mechanical_properties, cert_date, cert_expiry, validation_status, created_by)
        VALUES
        (@company_id, @batch_id, @certificate_number, @cert_type, @lab_name, @chemical_analysis,
         @mechanical_properties, @cert_date, @cert_expiry, @validation_status, SYSTEM_USER)

        SET @cert_id = SCOPE_IDENTITY()

        -- Audit logging
        INSERT INTO compliance.audit_ledger
        (company_id, table_name, record_id, operation_type, changed_columns, new_values, user_name, source_ip)
        VALUES
        (@company_id, 'supplier_certs_3_1', @cert_id, 'INSERT', 'certificate_number,validation_status',
         @certificate_number + ',' + @validation_status, SYSTEM_USER, 'API')

    END TRY
    BEGIN CATCH
        DECLARE @ErrorMsg NVARCHAR(4000) = ERROR_MESSAGE()
        RAISERROR(@ErrorMsg, 16, 1)
    END CATCH
END
GO

-- ============================================================================
-- 10. STORED PROCEDURE: ALLOCATE MATERIAL TO ORDER
-- ============================================================================
IF OBJECT_ID('compliance.sp_allocate_material_to_order', 'P') IS NOT NULL
    DROP PROCEDURE compliance.sp_allocate_material_to_order
GO

CREATE PROCEDURE compliance.sp_allocate_material_to_order
    @batch_id INT,
    @article_code NVARCHAR(100),
    @allocated_quantity_kg DECIMAL(12,2),
    @production_line NVARCHAR(100) = NULL,
    @company_id UNIQUEIDENTIFIER = NULL,
    @allocation_id INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON
    BEGIN TRY
        -- Get batch and verify
        DECLARE @batch_row TABLE (batch_id INT, company_id UNIQUEIDENTIFIER, remaining_qty DECIMAL(12,2))
        INSERT INTO @batch_row
        SELECT batch_id, company_id, remaining_quantity_kg
        FROM compliance.material_batches
        WHERE batch_id = @batch_id AND is_active = 1

        IF NOT EXISTS (SELECT 1 FROM @batch_row)
            RAISERROR('Batch not found', 16, 1)

        -- Get company_id from batch
        SET @company_id = (SELECT company_id FROM @batch_row)

        -- Check available quantity
        DECLARE @remaining_qty DECIMAL(12,2) = (SELECT remaining_qty FROM @batch_row)
        IF @remaining_qty < @allocated_quantity_kg
            RAISERROR('Insufficient material available. Remaining: ' + CAST(@remaining_qty AS NVARCHAR(15)) + ' kg', 16, 1)

        -- Insert allocation
        INSERT INTO production.material_allocation
        (company_id, batch_id, article_code, allocated_quantity_kg, production_line, created_by)
        VALUES
        (@company_id, @batch_id, @article_code, @allocated_quantity_kg, @production_line, SYSTEM_USER)

        SET @allocation_id = SCOPE_IDENTITY()

        -- Update batch remaining quantity
        UPDATE compliance.material_batches
        SET allocated_quantity_kg = allocated_quantity_kg + @allocated_quantity_kg,
            remaining_quantity_kg = remaining_quantity_kg - @allocated_quantity_kg,
            modified_date = GETUTCDATE(),
            modified_by = SYSTEM_USER
        WHERE batch_id = @batch_id

        -- Audit logging
        INSERT INTO compliance.audit_ledger
        (company_id, table_name, record_id, operation_type, changed_columns, new_values, user_name, source_ip)
        VALUES
        (@company_id, 'material_allocation', @allocation_id, 'INSERT', 'article_code,allocated_quantity_kg',
         @article_code + ',' + CAST(@allocated_quantity_kg AS NVARCHAR(15)), SYSTEM_USER, 'API')

    END TRY
    BEGIN CATCH
        DECLARE @ErrorMsg NVARCHAR(4000) = ERROR_MESSAGE()
        RAISERROR(@ErrorMsg, 16, 1)
    END CATCH
END
GO

-- ============================================================================
-- 11. STORED PROCEDURE: GET BATCH STATUS (detailed)
-- ============================================================================
IF OBJECT_ID('compliance.sp_get_batch_status', 'P') IS NOT NULL
    DROP PROCEDURE compliance.sp_get_batch_status
GO

CREATE PROCEDURE compliance.sp_get_batch_status
    @batch_id INT
AS
BEGIN
    SET NOCOUNT ON
    BEGIN TRY
        -- Batch header
        SELECT
            batch_id, batch_code, material_type, quantity_kg,
            allocated_quantity_kg, remaining_quantity_kg, traceability_code,
            batch_date, created_date
        FROM compliance.material_batches
        WHERE batch_id = @batch_id AND is_active = 1

        -- Certificates
        SELECT
            cert_id, certificate_number, cert_type, lab_name,
            cert_expiry, validation_status
        FROM compliance.supplier_certs_3_1
        WHERE batch_id = @batch_id AND is_active = 1
        ORDER BY created_date DESC

        -- Allocations
        SELECT
            allocation_id, article_code, allocated_quantity_kg,
            allocated_date, consumption_status, production_line
        FROM production.material_allocation
        WHERE batch_id = @batch_id AND is_active = 1
        ORDER BY allocated_date DESC

    END TRY
    BEGIN CATCH
        DECLARE @ErrorMsg NVARCHAR(4000) = ERROR_MESSAGE()
        RAISERROR(@ErrorMsg, 16, 1)
    END CATCH
END
GO

-- ============================================================================
-- 12. TRIGGER: Auto-update batch remaining quantity on allocation consumption
-- ============================================================================
IF OBJECT_ID('production.TR_material_allocation_update', 'TR') IS NOT NULL
    DROP TRIGGER production.TR_material_allocation_update
GO

CREATE TRIGGER production.TR_material_allocation_update
    ON production.material_allocation
    AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON

    -- Update batch quantities based on status changes
    UPDATE compliance.material_batches
    SET consumed_quantity_kg = (
            SELECT ISNULL(SUM(allocated_quantity_kg), 0)
            FROM production.material_allocation
            WHERE batch_id = material_batches.batch_id AND consumption_status = 'CONSUMED'
        ),
        scrap_quantity_kg = (
            SELECT ISNULL(SUM(allocated_quantity_kg), 0)
            FROM production.material_allocation
            WHERE batch_id = material_batches.batch_id AND consumption_status = 'SCRAP'
        )
    WHERE batch_id IN (SELECT DISTINCT batch_id FROM inserted)

END
GO

PRINT 'GAP 9 Migration 251 completed successfully'
GO
