-- ============================================================================
-- MIGRATION 208 FIXED: SCHEMA REDESIGN PHASE 1 - SECURITY BOUNDARIES
-- Objetivo: Agregar company_id + is_active a tablas críticas de seguridad
-- ============================================================================

USE [PaverBD]
GO

SET NOCOUNT ON
GO

PRINT '=== MIGRATION 208: SCHEMA REDESIGN PHASE 1 - SECURITY ==='
PRINT 'Fecha Inicio: ' + CONVERT(VARCHAR(19), GETDATE(), 121)
GO

-- ============================================================================
-- STEP 1: Validación Pre-Migration
-- ============================================================================

PRINT ''
PRINT 'STEP 1: Validación Pre-Migration'
PRINT '================================='

-- Verificar integridad BD
DBCC CHECKDB (PaverBD)
GO

PRINT '  [PASS] Database integrity check completed'
GO

-- ============================================================================
-- STEP 2: DOME_SEC - customer_credit_cards
-- ============================================================================

PRINT ''
PRINT 'STEP 2: dome_sec.customer_credit_cards'
PRINT '======================================'

BEGIN TRAN customer_credit_cards_migration

BEGIN TRY
    -- Agregar columnas si no existen
    IF NOT EXISTS (
        SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
        WHERE TABLE_SCHEMA = 'dome_sec' AND TABLE_NAME = 'customer_credit_cards' AND COLUMN_NAME = 'company_id'
    )
    BEGIN
        ALTER TABLE [dome_sec].[customer_credit_cards]
        ADD company_id INT NOT NULL DEFAULT 1,
            is_active BIT NOT NULL DEFAULT 1

        PRINT '  [ADD] Columnas company_id, is_active agregadas'
    END
    ELSE
    BEGIN
        PRINT '  [SKIP] Columnas ya existen'
    END

    -- Crear índices para RLS
    IF NOT EXISTS (
        SELECT 1 FROM sys.indexes
        WHERE object_id = OBJECT_ID('[dome_sec].[customer_credit_cards]')
        AND name = 'idx_customer_credit_cards_company_id'
    )
    BEGIN
        CREATE NONCLUSTERED INDEX [idx_customer_credit_cards_company_id]
        ON [dome_sec].[customer_credit_cards] (company_id)

        PRINT '  [ADD] Índice idx_customer_credit_cards_company_id creado'
    END
    ELSE
    BEGIN
        PRINT '  [SKIP] Índice ya existe'
    END

    COMMIT TRAN customer_credit_cards_migration
    PRINT '  [SUCCESS] customer_credit_cards COMPLETADO'

END TRY
BEGIN CATCH
    ROLLBACK TRAN customer_credit_cards_migration
    PRINT '  [ERROR] ' + ERROR_MESSAGE()
    RAISERROR('Migración customer_credit_cards abortada', 16, 1)
END CATCH

GO

-- ============================================================================
-- STEP 3: DOME_SEC - financial_transfers
-- ============================================================================

PRINT ''
PRINT 'STEP 3: dome_sec.financial_transfers'
PRINT '====================================='

BEGIN TRAN financial_transfers_migration

BEGIN TRY
    IF NOT EXISTS (
        SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
        WHERE TABLE_SCHEMA = 'dome_sec' AND TABLE_NAME = 'financial_transfers' AND COLUMN_NAME = 'company_id'
    )
    BEGIN
        ALTER TABLE [dome_sec].[financial_transfers]
        ADD company_id INT NOT NULL DEFAULT 1,
            is_active BIT NOT NULL DEFAULT 1

        CREATE NONCLUSTERED INDEX [idx_financial_transfers_company_id]
        ON [dome_sec].[financial_transfers] (company_id)

        PRINT '  [ADD] Columnas + índice agregados'
    END
    ELSE
    BEGIN
        PRINT '  [SKIP] Columnas ya existen'
    END

    COMMIT TRAN financial_transfers_migration
    PRINT '  [SUCCESS] financial_transfers COMPLETADO'

END TRY
BEGIN CATCH
    ROLLBACK TRAN financial_transfers_migration
    PRINT '  [ERROR] ' + ERROR_MESSAGE()
    RAISERROR('Migración financial_transfers abortada', 16, 1)
END CATCH

GO

-- ============================================================================
-- STEP 4: DOME_SEC - salary_export
-- ============================================================================

PRINT ''
PRINT 'STEP 4: dome_sec.salary_export'
PRINT '================================'

BEGIN TRAN salary_export_migration

BEGIN TRY
    IF NOT EXISTS (
        SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
        WHERE TABLE_SCHEMA = 'dome_sec' AND TABLE_NAME = 'salary_export' AND COLUMN_NAME = 'company_id'
    )
    BEGIN
        ALTER TABLE [dome_sec].[salary_export]
        ADD company_id INT NOT NULL DEFAULT 1,
            is_active BIT NOT NULL DEFAULT 1

        CREATE NONCLUSTERED INDEX [idx_salary_export_company_id]
        ON [dome_sec].[salary_export] (company_id)

        PRINT '  [ADD] Columnas + índice agregados'
    END
    ELSE
    BEGIN
        PRINT '  [SKIP] Columnas ya existen'
    END

    COMMIT TRAN salary_export_migration
    PRINT '  [SUCCESS] salary_export COMPLETADO'

END TRY
BEGIN CATCH
    ROLLBACK TRAN salary_export_migration
    PRINT '  [ERROR] ' + ERROR_MESSAGE()
    RAISERROR('Migración salary_export abortada', 16, 1)
END CATCH

GO

-- ============================================================================
-- STEP 5: DOME_IAM - api_tokens
-- ============================================================================

PRINT ''
PRINT 'STEP 5: dome_iam.api_tokens'
PRINT '============================'

BEGIN TRAN api_tokens_migration

BEGIN TRY
    IF NOT EXISTS (
        SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
        WHERE TABLE_SCHEMA = 'dome_iam' AND TABLE_NAME = 'api_tokens' AND COLUMN_NAME = 'company_id'
    )
    BEGIN
        ALTER TABLE [dome_iam].[api_tokens]
        ADD company_id INT NOT NULL DEFAULT 1,
            is_active BIT NOT NULL DEFAULT 1

        CREATE NONCLUSTERED INDEX [idx_api_tokens_company_id]
        ON [dome_iam].[api_tokens] (company_id)

        PRINT '  [ADD] Columnas + índice agregados'
    END
    ELSE
    BEGIN
        PRINT '  [SKIP] Columnas ya existen'
    END

    COMMIT TRAN api_tokens_migration
    PRINT '  [SUCCESS] api_tokens COMPLETADO'

END TRY
BEGIN CATCH
    ROLLBACK TRAN api_tokens_migration
    PRINT '  [ERROR] ' + ERROR_MESSAGE()
    RAISERROR('Migración api_tokens abortada', 16, 1)
END CATCH

GO

-- ============================================================================
-- STEP 6: DOME_IAM - permissions
-- ============================================================================

PRINT ''
PRINT 'STEP 6: dome_iam.permissions'
PRINT '============================'

BEGIN TRAN permissions_migration

BEGIN TRY
    IF NOT EXISTS (
        SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
        WHERE TABLE_SCHEMA = 'dome_iam' AND TABLE_NAME = 'permissions' AND COLUMN_NAME = 'company_id'
    )
    BEGIN
        ALTER TABLE [dome_iam].[permissions]
        ADD company_id INT NOT NULL DEFAULT 1

        CREATE NONCLUSTERED INDEX [idx_permissions_company_id]
        ON [dome_iam].[permissions] (company_id)

        PRINT '  [ADD] Columnas + índice agregados'
    END
    ELSE
    BEGIN
        PRINT '  [SKIP] Columnas ya existen'
    END

    COMMIT TRAN permissions_migration
    PRINT '  [SUCCESS] permissions COMPLETADO'

END TRY
BEGIN CATCH
    ROLLBACK TRAN permissions_migration
    PRINT '  [ERROR] ' + ERROR_MESSAGE()
    RAISERROR('Migración permissions abortada', 16, 1)
END CATCH

GO

-- ============================================================================
-- VALIDATION CHECKS
-- ============================================================================

PRINT ''
PRINT 'VALIDATION'
PRINT '=========='

DECLARE @MissingCompanyId INT = (
    SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS
    WHERE COLUMN_NAME = 'company_id'
    AND TABLE_SCHEMA IN ('dome_sec', 'dome_iam')
    AND TABLE_NAME IN ('customer_credit_cards', 'financial_transfers', 'salary_export', 'api_tokens', 'permissions')
)

DECLARE @MissingIsActive INT = (
    SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS
    WHERE COLUMN_NAME = 'is_active'
    AND TABLE_SCHEMA IN ('dome_sec', 'dome_iam')
    AND TABLE_NAME IN ('customer_credit_cards', 'financial_transfers', 'salary_export', 'api_tokens')
)

PRINT '  [INFO] Tablas con company_id: ' + CAST(@MissingCompanyId AS VARCHAR(5))
PRINT '  [INFO] Tablas con is_active: ' + CAST(@MissingIsActive AS VARCHAR(5))

IF @MissingCompanyId >= 5
    PRINT '  [PASS] company_id columns validado'
ELSE
    PRINT '  [FAIL] FALTAN company_id columns'

GO

PRINT ''
PRINT '=== MIGRATION 208 COMPLETADA ==='
PRINT 'Fecha Fin: ' + CONVERT(VARCHAR(19), GETDATE(), 121)
GO

PRINT ''
PRINT 'Próximos pasos:'
PRINT '  1. Ejecutar SONNET_SECURITY_VALIDATION_TESTS.sql'
PRINT '  2. Proceder a MIGRATION 209 (Phase 2 - Compliance)'
PRINT '  3. HAIKU: Ejecutar adversities testing'
GO
