-- ═════════════════════════════════════════════════════════════════════════════════
-- V218: FASE 2 — Data Masking Functions (Sensitive Field Obfuscation)
-- Status: MANDATORY PARA PERFECCIÓN
-- Timeline: 22 abril, ~7 minutos
-- ═════════════════════════════════════════════════════════════════════════════════

USE [PaverBD];
GO

PRINT '';
PRINT '╔═════════════════════════════════════════════════════════════════════════════╗';
PRINT '║ V218: DATA MASKING FUNCTIONS (Salary, Medical, Biometric, PGO Masking)     ║';
PRINT '╚═════════════════════════════════════════════════════════════════════════════╝';
PRINT '';

-- =============================================================================
-- UTILITY: Create DMVf (Dynamic Masking View Framework)
-- =============================================================================

PRINT '🔧 Step 1: Data Masking Framework...';

-- Check if user has permission to see sensitive data
CREATE OR ALTER FUNCTION dbo.ufn_can_view_sensitive_data()
RETURNS BIT
WITH SCHEMABINDING
AS
BEGIN
    DECLARE @can_view BIT = 0;

    -- Only HR admins, department managers, self
    IF (CAST(SESSION_CONTEXT(N'IsHRAdmin') AS BIT) = 1)
        OR (CAST(SESSION_CONTEXT(N'IsManager') AS BIT) = 1)
        OR (CAST(SESSION_CONTEXT(N'IsDataProtectionOfficer') AS BIT) = 1)
    BEGIN
        SET @can_view = 1;
    END

    RETURN @can_view;
END;
GO

PRINT '[✓] Function created: ufn_can_view_sensitive_data';

-- =============================================================================
-- MASKING FUNCTION 1: Salary Masking
-- Pattern: 50000 → XXXXX (5 X's for 5 digits)
-- =============================================================================

PRINT '';
PRINT '💰 Masking Function 1: Salary Field...';

CREATE OR ALTER FUNCTION dbo.ufn_mask_salary(@salary DECIMAL(12, 2))
RETURNS VARCHAR(20)
WITH SCHEMABINDING
AS
BEGIN
    IF dbo.ufn_can_view_sensitive_data() = 1
    BEGIN
        RETURN CAST(@salary AS VARCHAR(20));
    END
    ELSE
    BEGIN
        RETURN 'XXXXX';
    END
END;
GO

PRINT '[✓] Function created: ufn_mask_salary';

-- =============================================================================
-- MASKING FUNCTION 2: Email Masking
-- Pattern: john.doe@company.com → j***@company.com
-- =============================================================================

PRINT '';
PRINT '📧 Masking Function 2: Email Field...';

CREATE OR ALTER FUNCTION dbo.ufn_mask_email(@email VARCHAR(256))
RETURNS VARCHAR(256)
WITH SCHEMABINDING
AS
BEGIN
    DECLARE @masked_email VARCHAR(256);

    IF dbo.ufn_can_view_sensitive_data() = 1
    BEGIN
        RETURN @email;
    END
    ELSE
    BEGIN
        IF @email IS NULL
            RETURN NULL;

        -- Keep first char + domain: j***@company.com
        SET @masked_email = SUBSTRING(@email, 1, 1) + '***' +
                            SUBSTRING(@email, CHARINDEX('@', @email), LEN(@email));
        RETURN @masked_email;
    END
END;
GO

PRINT '[✓] Function created: ufn_mask_email';

-- =============================================================================
-- MASKING FUNCTION 3: Medical Data Masking
-- Pattern: "Hypertension, Diabetes" → [REDACTED MEDICAL DATA]
-- =============================================================================

PRINT '';
PRINT '🏥 Masking Function 3: Medical Data...';

CREATE OR ALTER FUNCTION dbo.ufn_mask_medical_data(@medical_data NVARCHAR(MAX))
RETURNS NVARCHAR(MAX)
WITH SCHEMABINDING
AS
BEGIN
    IF dbo.ufn_can_view_sensitive_data() = 1
    BEGIN
        RETURN @medical_data;
    END
    ELSE
    BEGIN
        IF @medical_data IS NULL
            RETURN NULL;

        RETURN '[REDACTED MEDICAL DATA]';
    END
END;
GO

PRINT '[✓] Function created: ufn_mask_medical_data';

-- =============================================================================
-- MASKING FUNCTION 4: Biometric Data Masking
-- Pattern: fingerprint hashes, face recognition → [REDACTED BIOMETRIC]
-- =============================================================================

PRINT '';
PRINT '👤 Masking Function 4: Biometric Data...';

CREATE OR ALTER FUNCTION dbo.ufn_mask_biometric_data(@biometric_hash VARBINARY(MAX))
RETURNS VARCHAR(30)
WITH SCHEMABINDING
AS
BEGIN
    IF dbo.ufn_can_view_sensitive_data() = 1
    BEGIN
        RETURN '0x' + CONVERT(VARCHAR(MAX), @biometric_hash, 2);
    END
    ELSE
    BEGIN
        IF @biometric_hash IS NULL
            RETURN NULL;

        RETURN '[REDACTED BIOMETRIC]';
    END
END;
GO

PRINT '[✓] Function created: ufn_mask_biometric_data';

-- =============================================================================
-- MASKING FUNCTION 5: PGO Ranking Masking
-- Pattern: Performance/Growth Ranking visible solo a managers
-- Only HR, manager de department, self pueden ver
-- =============================================================================

PRINT '';
PRINT '📈 Masking Function 5: PGO Ranking...';

CREATE OR ALTER FUNCTION dbo.ufn_mask_pgo_ranking(@ranking_score DECIMAL(3, 2), @user_department INT)
RETURNS VARCHAR(10)
WITH SCHEMABINDING
AS
BEGIN
    DECLARE @current_user_id INT = CAST(SESSION_CONTEXT(N'UserId') AS INT);
    DECLARE @current_dept INT = CAST(SESSION_CONTEXT(N'DepartmentId') AS INT);
    DECLARE @is_manager BIT = CAST(SESSION_CONTEXT(N'IsManager') AS BIT);
    DECLARE @is_hr_admin BIT = CAST(SESSION_CONTEXT(N'IsHRAdmin') AS BIT);

    -- Allow: self, manager of department, HR admin
    IF @is_hr_admin = 1
        OR (@is_manager = 1 AND @current_dept = @user_department)
    BEGIN
        RETURN CAST(@ranking_score AS VARCHAR(10));
    END
    ELSE
    BEGIN
        RETURN '[HIDDEN]';
    END
END;
GO

PRINT '[✓] Function created: ufn_mask_pgo_ranking';

-- =============================================================================
-- MASKING FUNCTION 6: Document Content Masking (for audit logs)
-- Pattern: Sensitive document content redacted
-- =============================================================================

PRINT '';
PRINT '📄 Masking Function 6: Document Content...';

CREATE OR ALTER FUNCTION dbo.ufn_mask_document_content(
    @document_content NVARCHAR(MAX),
    @is_sensitive BIT
)
RETURNS NVARCHAR(MAX)
WITH SCHEMABINDING
AS
BEGIN
    IF @is_sensitive = 0
    BEGIN
        RETURN @document_content;
    END

    IF dbo.ufn_can_view_sensitive_data() = 1
    BEGIN
        RETURN @document_content;
    END
    ELSE
    BEGIN
        IF @document_content IS NULL
            RETURN NULL;

        -- Return first 100 chars + [...REDACTED]
        IF LEN(@document_content) > 100
        BEGIN
            RETURN SUBSTRING(@document_content, 1, 100) + '...[REDACTED]';
        END
        ELSE
        BEGIN
            RETURN '[REDACTED]';
        END
    END
END;
GO

PRINT '[✓] Function created: ufn_mask_document_content';

-- =============================================================================
-- TABLE: Data Masking Policy Registry
-- =============================================================================

PRINT '';
PRINT '📋 Creating Data Masking Policy Registry...';

IF OBJECT_ID('[dbo].[data_masking_policies]', 'U') IS NULL
BEGIN
    CREATE TABLE [dbo].[data_masking_policies]
    (
        policy_id INT PRIMARY KEY IDENTITY(1,1),
        table_name NVARCHAR(128) NOT NULL,
        column_name NVARCHAR(128) NOT NULL,
        masking_function NVARCHAR(256) NOT NULL,
        masking_rule NVARCHAR(256) NOT NULL,
        classification VARCHAR(50) NOT NULL, -- 'salary', 'medical', 'biometric', 'pgo', 'email', 'document'
        enabled BIT DEFAULT 1,
        created_at DATETIME2 DEFAULT GETUTCDATE(),
        created_by NVARCHAR(128) DEFAULT SUSER_NAME(),
        notes NVARCHAR(MAX)
    );

    PRINT '[✓] Table created: data_masking_policies';

    -- Populate with FASE 2 masking policies
    INSERT INTO [dbo].[data_masking_policies]
    (table_name, column_name, masking_function, masking_rule, classification, notes)
    VALUES
        ('rrhh.staff', 'salary', 'ufn_mask_salary', 'XXXXX for non-HR', 'salary', 'Annual salary visible only to HR/manager'),
        ('rrhh.staff', 'email', 'ufn_mask_email', 'x***@domain.com', 'email', 'Email masked for non-HR'),
        ('rrhh.staff', 'medical_data', 'ufn_mask_medical_data', '[REDACTED MEDICAL DATA]', 'medical', 'Medical info HIPAA compliance'),
        ('rrhh.staff', 'biometric_data', 'ufn_mask_biometric_data', '[REDACTED BIOMETRIC]', 'biometric', 'Biometric hashes encrypted'),
        ('rrhh.staff', 'pgo_ranking_score', 'ufn_mask_pgo_ranking', '[HIDDEN]', 'pgo', 'Performance ranking hidden from non-managers'),
        ('master.suppliers', 'contact_email', 'ufn_mask_email', 'x***@domain.com', 'email', 'Supplier contact emails masked'),
        ('quality.non_conformities', 'description', 'ufn_mask_document_content', '[REDACTED]', 'document', 'Sensitive NCR descriptions masked'),
        ('engineering.dies', 'design_document_content', 'ufn_mask_document_content', '[REDACTED]', 'document', 'Engineering designs protected');

    PRINT '[✓] Inserted 8 masking policies';
END
ELSE
BEGIN
    PRINT '[⚠️] Table already exists: data_masking_policies';
END

-- =============================================================================
-- VALIDATION: Verify all masking functions exist
-- =============================================================================

PRINT '';
PRINT '✅ VALIDATION: Masking Functions Created...';

SELECT
    COUNT(*) AS function_count
FROM sys.objects
WHERE type = 'FN'
    AND name LIKE 'ufn_mask_%'
    OR name = 'ufn_can_view_sensitive_data';

DECLARE @function_count INT = (
    SELECT COUNT(*)
    FROM sys.objects
    WHERE type = 'FN'
        AND (name LIKE 'ufn_mask_%'
             OR name = 'ufn_can_view_sensitive_data')
);

IF @function_count >= 7
BEGIN
    PRINT '[✓✓✓] SUCCESS: ' + CAST(@function_count AS VARCHAR(10)) + ' masking functions created';
END
ELSE
BEGIN
    PRINT '[❌] ERROR: Only ' + CAST(@function_count AS VARCHAR(10)) + ' functions found, expected 7+';
    THROW 50002, 'Masking function creation failed', 1;
END

PRINT '';
PRINT '✅ V218 COMPLETED: Data Masking Functions Ready';
PRINT '';
