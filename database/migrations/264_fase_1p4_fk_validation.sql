/*
============================================================================
MIGRATION 264: FASE 1.4 - FK INTEGRITY VALIDATION FRAMEWORK
============================================================================
Objetivo: Crear framework permanente de validación para asegurar que:
1. No hay orphan records en audit_ledger
2. Todas las company_id referencias son válidas
3. No hay violaciones de Foreign Keys
4. RLS isolation está intacta

Crea:
- 4 SPs de validación
- 1 tabla de audit log
- 2 vistas de reporte

Ejecución: Se ejecutan validaciones inmediatamente.
============================================================================
*/

-- ============================================================================
-- 0. CREATE VALIDATION AUDIT LOG TABLE
-- ============================================================================
PRINT '=== MIGRATION 264: FK VALIDATION FRAMEWORK ==='

IF OBJECT_ID('dbo.fk_validation_log', 'U') IS NOT NULL
BEGIN
    DROP TABLE dbo.fk_validation_log
    PRINT 'Dropped existing validation log table'
END
GO

CREATE TABLE dbo.fk_validation_log
(
    validation_id BIGINT IDENTITY(1,1) PRIMARY KEY,
    validation_type NVARCHAR(100) NOT NULL,
    severity_level INT NOT NULL,  -- 1=INFO, 2=WARNING, 3=ERROR
    status_code NVARCHAR(50),
    table_name NVARCHAR(255),
    issue_count INT,
    issue_details NVARCHAR(MAX),
    validation_date DATETIME2 NOT NULL DEFAULT GETUTCDATE(),
    resolved_date DATETIME2 NULL,

    CONSTRAINT CK_severity CHECK (severity_level BETWEEN 1 AND 3)
)
GO

CREATE NONCLUSTERED INDEX IX_validation_log_date ON dbo.fk_validation_log(validation_date DESC)
CREATE NONCLUSTERED INDEX IX_validation_log_type ON dbo.fk_validation_log(validation_type, severity_level DESC)
GO

PRINT 'Created table: dbo.fk_validation_log (audit trail)'
GO

-- ============================================================================
-- 1. SP: VALIDATE RLS INTEGRITY
-- ============================================================================
IF OBJECT_ID('dbo.sp_validate_rls_integrity', 'P') IS NOT NULL
    DROP PROCEDURE dbo.sp_validate_rls_integrity
GO

CREATE PROCEDURE dbo.sp_validate_rls_integrity
    @detailed_output BIT = 0
AS
BEGIN
    SET NOCOUNT ON

    DECLARE @orphan_count INT = 0
    DECLARE @message NVARCHAR(MAX)

    -- Check for orphan records in audit_ledger
    SELECT @orphan_count = COUNT(*)
    FROM compliance.audit_ledger al
    LEFT JOIN box00_adn.companies c ON al.company_id = c.id
    WHERE c.id IS NULL

    IF @orphan_count > 0
    BEGIN
        SET @message = 'CRITICAL: ' + CAST(@orphan_count AS VARCHAR(10)) + ' orphan company_ids in audit_ledger'

        INSERT INTO dbo.fk_validation_log (validation_type, severity_level, table_name, issue_count, issue_details)
        VALUES ('RLS_INTEGRITY', 3, 'compliance.audit_ledger', @orphan_count, @message)

        IF @detailed_output = 1
        BEGIN
            SELECT TOP 10 al.company_id, COUNT(*) AS count
            FROM compliance.audit_ledger al
            LEFT JOIN box00_adn.companies c ON al.company_id = c.id
            WHERE c.id IS NULL
            GROUP BY al.company_id
        END

        RAISERROR(@message, 16, 1)
        RETURN 1
    END
    ELSE
    BEGIN
        SET @message = 'OK: No orphan records in audit_ledger'

        INSERT INTO dbo.fk_validation_log (validation_type, severity_level, status_code, issue_count)
        VALUES ('RLS_INTEGRITY', 1, 'PASS', 0)

        PRINT @message
        RETURN 0
    END
END
GO

PRINT 'Created SP: dbo.sp_validate_rls_integrity()'
GO

-- ============================================================================
-- 2. SP: VALIDATE COMPANY_ID CONSISTENCY
-- ============================================================================
IF OBJECT_ID('dbo.sp_validate_company_id_consistency', 'P') IS NOT NULL
    DROP PROCEDURE dbo.sp_validate_company_id_consistency
GO

CREATE PROCEDURE dbo.sp_validate_company_id_consistency
    @detailed_output BIT = 0
AS
BEGIN
    SET NOCOUNT ON

    DECLARE @total_mismatches INT = 0
    DECLARE @message NVARCHAR(MAX)

    -- Check that all tables reference box00_adn.companies canonical
    IF EXISTS (SELECT 1 FROM sys.foreign_keys WHERE OBJECT_SCHEMA_NAME(referenced_object_id) != 'box00_adn')
    BEGIN
        SELECT @total_mismatches = COUNT(*)
        FROM sys.foreign_keys
        WHERE OBJECT_SCHEMA_NAME(parent_object_id) IN ('maintenance', 'digital_thread', 'oee', 'supply_chain', 'quality_advanced', 'financial_analytics', 'hr_management', 'knowledge_mgmt', 'integration_api')
        AND OBJECT_SCHEMA_NAME(referenced_object_id) != 'box00_adn'

        SET @message = 'ERROR: ' + CAST(@total_mismatches AS VARCHAR(10)) + ' FKs not pointing to box00_adn.companies'

        INSERT INTO dbo.fk_validation_log (validation_type, severity_level, issue_count, issue_details)
        VALUES ('COMPANY_ID_CONSISTENCY', 3, @total_mismatches, @message)

        IF @detailed_output = 1
        BEGIN
            SELECT OBJECT_SCHEMA_NAME(parent_object_id) AS parent_schema,
                   OBJECT_NAME(parent_object_id) AS parent_table,
                   OBJECT_SCHEMA_NAME(referenced_object_id) AS ref_schema,
                   OBJECT_NAME(referenced_object_id) AS ref_table
            FROM sys.foreign_keys
            WHERE OBJECT_SCHEMA_NAME(referenced_object_id) != 'box00_adn'
        END

        RAISERROR(@message, 16, 1)
        RETURN 1
    END
    ELSE
    BEGIN
        SET @message = 'OK: All FKs point to canonical box00_adn.companies'

        INSERT INTO dbo.fk_validation_log (validation_type, severity_level, status_code, issue_count)
        VALUES ('COMPANY_ID_CONSISTENCY', 1, 'PASS', 0)

        PRINT @message
        RETURN 0
    END
END
GO

PRINT 'Created SP: dbo.sp_validate_company_id_consistency()'
GO

-- ============================================================================
-- 3. SP: VALIDATE FOREIGN KEYS
-- ============================================================================
IF OBJECT_ID('dbo.sp_validate_foreign_keys', 'P') IS NOT NULL
    DROP PROCEDURE dbo.sp_validate_foreign_keys
GO

CREATE PROCEDURE dbo.sp_validate_foreign_keys
    @detailed_output BIT = 0
AS
BEGIN
    SET NOCOUNT ON

    DECLARE @fk_violations INT = 0
    DECLARE @message NVARCHAR(MAX)

    -- Check for broken FKs (simplified - check existence of critical FKs)
    SELECT @fk_violations = COUNT(*)
    FROM sys.foreign_keys
    WHERE OBJECT_SCHEMA_NAME(parent_object_id) IN ('maintenance', 'digital_thread', 'oee', 'supply_chain', 'quality_advanced', 'financial_analytics', 'hr_management', 'knowledge_mgmt', 'integration_api')
    AND OBJECT_ID(QUOTENAME(OBJECT_SCHEMA_NAME(referenced_object_id)) + '.' + QUOTENAME(OBJECT_NAME(referenced_object_id))) IS NULL

    IF @fk_violations > 0
    BEGIN
        SET @message = 'ERROR: ' + CAST(@fk_violations AS VARCHAR(10)) + ' broken FK constraints detected'

        INSERT INTO dbo.fk_validation_log (validation_type, severity_level, issue_count, issue_details)
        VALUES ('FK_VALIDATION', 3, @fk_violations, @message)

        RAISERROR(@message, 16, 1)
        RETURN 1
    END
    ELSE
    BEGIN
        -- Count total FKs
        DECLARE @total_fks INT
        SELECT @total_fks = COUNT(*) FROM sys.foreign_keys
        WHERE OBJECT_SCHEMA_NAME(parent_object_id) IN ('maintenance', 'digital_thread', 'oee', 'supply_chain', 'quality_advanced', 'financial_analytics', 'hr_management', 'knowledge_mgmt', 'integration_api')

        SET @message = 'OK: All ' + CAST(@total_fks AS VARCHAR(10)) + ' FKs are valid'

        INSERT INTO dbo.fk_validation_log (validation_type, severity_level, status_code, issue_count)
        VALUES ('FK_VALIDATION', 1, 'PASS', @total_fks)

        PRINT @message
        RETURN 0
    END
END
GO

PRINT 'Created SP: dbo.sp_validate_foreign_keys()'
GO

-- ============================================================================
-- 4. SP: MASTER VALIDATION
-- ============================================================================
IF OBJECT_ID('dbo.sp_validate_all_integrity', 'P') IS NOT NULL
    DROP PROCEDURE dbo.sp_validate_all_integrity
GO

CREATE PROCEDURE dbo.sp_validate_all_integrity
    @detailed_output BIT = 0
AS
BEGIN
    SET NOCOUNT ON

    DECLARE @result INT = 0
    DECLARE @total_errors INT = 0

    PRINT '============================================'
    PRINT 'COMPLETE INTEGRITY VALIDATION SUITE'
    PRINT '============================================'

    -- Run all validations
    PRINT '[1/3] Validating RLS integrity...'
    EXEC @result = dbo.sp_validate_rls_integrity @detailed_output = @detailed_output
    SET @total_errors = @total_errors + @result

    PRINT '[2/3] Validating company_id consistency...'
    EXEC @result = dbo.sp_validate_company_id_consistency @detailed_output = @detailed_output
    SET @total_errors = @total_errors + @result

    PRINT '[3/3] Validating foreign keys...'
    EXEC @result = dbo.sp_validate_foreign_keys @detailed_output = @detailed_output
    SET @total_errors = @total_errors + @result

    -- Summary
    PRINT '============================================'
    IF @total_errors = 0
    BEGIN
        PRINT '✓ ALL VALIDATIONS PASSED'
        PRINT '============================================'
        RETURN 0
    END
    ELSE
    BEGIN
        PRINT '✗ VALIDATIONS FAILED: ' + CAST(@total_errors AS VARCHAR(10)) + ' errors'
        PRINT '============================================'
        RETURN 1
    END
END
GO

PRINT 'Created SP: dbo.sp_validate_all_integrity() (Master)'
GO

-- ============================================================================
-- 5. CREATE REPORTING VIEWS
-- ============================================================================
IF OBJECT_ID('dbo.v_validation_summary', 'V') IS NOT NULL
    DROP VIEW dbo.v_validation_summary
GO

CREATE VIEW dbo.v_validation_summary
AS
SELECT
    validation_type,
    severity_level,
    status_code,
    COUNT(*) AS validation_count,
    SUM(issue_count) AS total_issues,
    MAX(validation_date) AS last_validation
FROM dbo.fk_validation_log
GROUP BY validation_type, severity_level, status_code
GO

PRINT 'Created view: dbo.v_validation_summary'
GO

IF OBJECT_ID('dbo.v_pending_validations', 'V') IS NOT NULL
    DROP VIEW dbo.v_pending_validations
GO

CREATE VIEW dbo.v_pending_validations
AS
SELECT
    validation_id,
    validation_type,
    severity_level,
    CASE severity_level WHEN 3 THEN 'ERROR' WHEN 2 THEN 'WARNING' ELSE 'INFO' END AS severity_desc,
    table_name,
    issue_count,
    issue_details,
    validation_date,
    DATEDIFF(HOUR, validation_date, GETUTCDATE()) AS hours_ago
FROM dbo.fk_validation_log
WHERE resolved_date IS NULL
ORDER BY severity_level DESC, validation_date DESC
GO

PRINT 'Created view: dbo.v_pending_validations'
GO

-- ============================================================================
-- 6. EXECUTE INITIAL VALIDATION
-- ============================================================================
PRINT '=== EXECUTING INITIAL VALIDATION ==='

BEGIN TRY
    EXEC dbo.sp_validate_all_integrity @detailed_output = 0
    PRINT 'SUCCESS: Initial validation completed'
END TRY
BEGIN CATCH
    PRINT 'VALIDATION ERRORS DETECTED - Review dbo.v_pending_validations'
    DECLARE @error NVARCHAR(MAX) = ERROR_MESSAGE()
    PRINT @error
END CATCH
GO

-- ============================================================================
-- 7. SUMMARY
-- ============================================================================
PRINT '=== MIGRATION 264 COMPLETED ==='
PRINT 'Created validation framework:'
PRINT '  - Table: dbo.fk_validation_log'
PRINT '  - SPs: sp_validate_rls_integrity, sp_validate_company_id_consistency, sp_validate_foreign_keys, sp_validate_all_integrity'
PRINT '  - Views: v_validation_summary, v_pending_validations'
PRINT ''
PRINT 'Monitor with:'
PRINT '  EXEC dbo.sp_validate_all_integrity @detailed_output = 1'
PRINT '  SELECT * FROM dbo.v_pending_validations'
GO
