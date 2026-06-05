SET ANSI_NULLS ON; SET QUOTED_IDENTIFIER ON;
GO

PRINT '=== V262d: Finalize ===';
GO

-- ============================================================================
-- FIX 1: INV-007 query — usar COUNT(*) escalar
-- ============================================================================
PRINT '--- 1: INV-007 query escalar ---';
GO

UPDATE dbo.business_invariants
SET verification_query =
    'SELECT (SELECT COUNT(*) FROM (SELECT operator_id FROM production.operator_machine_sessions WHERE operator_checkout_at IS NULL AND is_active = 1 GROUP BY operator_id HAVING COUNT(*) > 1) sub)'
WHERE code = 'INV-007';

PRINT 'OK: INV-007 query escalar actualizada';
GO

-- ============================================================================
-- FIX 2: DROP + recrear quality.vda_audit_summary con company_id UUID
-- (tabla vacía, no se pierde nada)
-- ============================================================================
PRINT '--- 2: Recrear quality.vda_audit_summary con UUID ---';
GO

IF OBJECT_ID('quality.vda_audit_summary') IS NOT NULL
BEGIN
    DECLARE @rows_v INT = (SELECT COUNT(*) FROM quality.vda_audit_summary);
    IF @rows_v = 0
    BEGIN
        BEGIN TRY
            DROP TABLE quality.vda_audit_summary;
            CREATE TABLE quality.vda_audit_summary (
                id INT IDENTITY(1,1) NOT NULL,
                audit_date DATE NOT NULL,
                audit_type VARCHAR(30) NOT NULL,
                auditor_name NVARCHAR(200) NOT NULL,
                auditee_process NVARCHAR(200) NULL,
                overall_score DECIMAL(5,2) NULL,
                grade CHAR(1) NULL CONSTRAINT CK_vda_grade CHECK (grade IN ('A','B','C','D')),
                major_ncs INT NOT NULL DEFAULT 0,
                minor_ncs INT NOT NULL DEFAULT 0,
                observations NVARCHAR(2000) NULL,
                status VARCHAR(30) NOT NULL DEFAULT 'draft',
                company_id UNIQUEIDENTIFIER NOT NULL,
                created_by UNIQUEIDENTIFIER NULL,
                is_active BIT NOT NULL DEFAULT 1,
                created_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
                CONSTRAINT PK_vda_audit_summary PRIMARY KEY CLUSTERED (id)
            );
            PRINT 'OK: quality.vda_audit_summary recreada con company_id UUID';
        END TRY BEGIN CATCH
            PRINT 'ERR: ' + ERROR_MESSAGE();
        END CATCH
    END
    ELSE PRINT 'SKIP: tiene ' + CAST(@rows_v AS VARCHAR) + ' filas';
END
GO

-- ============================================================================
-- FIX 3: Re-trust FKs not-trusted restantes (forzar)
-- ============================================================================
PRINT '--- 3: Re-trust FKs not-trusted restantes ---';
GO

DECLARE @retrust NVARCHAR(MAX) = N'';
SELECT @retrust += N'BEGIN TRY ALTER TABLE ' + QUOTENAME(OBJECT_SCHEMA_NAME(parent_object_id)) + N'.' + QUOTENAME(OBJECT_NAME(parent_object_id))
    + N' WITH CHECK CHECK CONSTRAINT ' + QUOTENAME(name) + N';'
    + N' END TRY BEGIN CATCH PRINT ''SKIP ' + name + N': '' + ERROR_MESSAGE(); END CATCH;' + CHAR(10)
FROM sys.foreign_keys WHERE is_not_trusted = 1;

DECLARE @bytes INT = LEN(@retrust);
PRINT 'Generadas ' + CAST(@bytes AS VARCHAR) + ' chars de SQL retrust';

-- Ejecutar en batches si es muy grande
IF @bytes < 65000
BEGIN
    EXEC sp_executesql @retrust;
END
ELSE
BEGIN
    PRINT 'WARN: SQL muy grande, ejecutar manualmente';
END
GO

-- ============================================================================
-- VERIFICACION FINAL TOTAL
-- ============================================================================
PRINT '=== VERIFICACION FINAL TOTAL ===';

SELECT 'fks_not_trusted' AS metric, COUNT(*) AS valor FROM sys.foreign_keys WHERE is_not_trusted = 1
UNION ALL SELECT 'checks_not_trusted', COUNT(*) FROM sys.check_constraints WHERE is_not_trusted = 1
UNION ALL SELECT 'shadow_tables_dbo', COUNT(*) FROM sys.tables WHERE schema_id=SCHEMA_ID('dbo') AND name IN ('user_credentials_legacy','admin_session_tokens_old','payment_methods_backup','staff_salary_archive_2024','supplier_bank_details_tmp')
UNION ALL SELECT 'getdate_defaults', COUNT(*) FROM sys.columns c WHERE c.name IN ('created_at','modified_at','updated_at') AND OBJECT_DEFINITION(c.default_object_id) = '(getdate())'
UNION ALL SELECT 'company_id_int', COUNT(*) FROM sys.columns c JOIN sys.types t ON c.user_type_id=t.user_type_id WHERE c.name='company_id' AND t.name='int'
UNION ALL SELECT 'oms_sin_vda', COUNT(*) FROM production.operator_machine_sessions WHERE ended_at IS NOT NULL AND is_training_session=0 AND (cnc_program_name IS NULL OR work_instruction_version_id IS NULL OR material_lot_id IS NULL)
UNION ALL SELECT 'maintenance_overdue', COUNT(*) FROM maintenance.maintenance_schedules WHERE is_active=1 AND next_due_at < SYSUTCDATETIME();

PRINT '=== Invariantes ===';
EXEC dbo.sp_verify_all_invariants;
GO

PRINT '=== V262d COMPLETADA ===';
GO
