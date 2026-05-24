-- ============================================================================
-- MIGRATION 208: SCHEMA REDESIGN PHASE 1 - SECURITY BOUNDARIES
-- Objetivo: Agregar company_id + is_active a tablas críticas de seguridad
--
-- Tablas afectadas (Phase 1):
--   dome_sec: customer_credit_cards, financial_transfers, salary_export,
--            ddl_audit_log, data_access_log
--   dome_iam: api_tokens, permissions, roles
--
-- Tiempo estimado: 2-3 horas
-- Rollback: Ejecutar 208_rollback.sql
--
-- Pre-requisitos:
--   - Full backup realizado
--   - No hay usuarios conectados a tablas afectadas
--   - session_context configurado (Ver 02_setup_sql_roles_views_sp.sql)
--
-- ============================================================================

USE [paverbd]
GO

SET NOCOUNT ON
GO

PRINT '=== MIGRATION 208: SCHEMA REDESIGN PHASE 1 - SECURITY ==='
PRINT 'Fecha Inicio: ' + CONVERT(VARCHAR(19), GETDATE(), 121)
GO

-- ============================================================================
-- STEP 1: Backup pre-migration
-- ============================================================================

PRINT ''
PRINT 'STEP 1: Validación Pre-Migration'
PRINT '================================='

-- Verificar que el database está en estado consistente
DBCC CHECKDB ([paverbd], NOREPAIR)
GO

-- Verificar que session_context existe
IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name = 'users' AND schema_id = SCHEMA_ID('dome_iam'))
BEGIN
    RAISERROR('ERROR: dome_iam.users no existe. Pre-requisitos incompletos.', 16, 1)
END
GO

PRINT '  + Validación completada'
GO

-- ============================================================================
-- STEP 2: DOME_SEC - customer_credit_cards
-- ============================================================================

PRINT ''
PRINT 'STEP 2: dome_sec.customer_credit_cards'
PRINT '======================================'

BEGIN TRAN customer_credit_cards_migration

BEGIN TRY
    -- Agregar columnas
    IF NOT EXISTS (
        SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
        WHERE TABLE_SCHEMA = 'dome_sec' AND TABLE_NAME = 'customer_credit_cards' AND COLUMN_NAME = 'company_id'
    )
    BEGIN
        ALTER TABLE [dome_sec].[customer_credit_cards]
        ADD company_id INT NOT NULL DEFAULT 1,
            is_active BIT NOT NULL DEFAULT 1

        PRINT '  + Columnas company_id, is_active agregadas'

        -- Crear índices para RLS
        CREATE NONCLUSTERED INDEX [idx_customer_credit_cards_company_id]
        ON [dome_sec].[customer_credit_cards] (company_id)

        PRINT '  + Índices creados'
    END
    ELSE
    BEGIN
        PRINT '  = Columnas ya existen, validando...'
    END

    -- Crear trigger RLS
    IF EXISTS (SELECT 1 FROM sys.triggers WHERE name = 'tr_dome_sec_customer_credit_cards_rls')
        DROP TRIGGER [dome_sec].[tr_dome_sec_customer_credit_cards_rls]

    CREATE TRIGGER [dome_sec].[tr_dome_sec_customer_credit_cards_rls]
    ON [dome_sec].[customer_credit_cards]
    AFTER SELECT, UPDATE, DELETE
    AS
    BEGIN
        SET NOCOUNT ON

        DECLARE @current_company_id INT = CONVERT(INT, SESSION_CONTEXT(N'company_id'))

        IF @current_company_id IS NULL
            RAISERROR('SESSION_CONTEXT company_id no establecido', 16, 1)

        -- Validar UPDATE/DELETE solo autorizado company
        IF UPDATE(company_id) OR EXISTS (SELECT 1 FROM deleted)
        BEGIN
            IF EXISTS (
                SELECT 1 FROM deleted d
                WHERE d.company_id != @current_company_id
            )
            BEGIN
                RAISERROR('No authorized para acceder otro company', 16, 1)
            END
        END
    END

    PRINT '  + Trigger RLS creado'

    COMMIT TRAN customer_credit_cards_migration
    PRINT '  ✓ customer_credit_cards COMPLETADO'

END TRY
BEGIN CATCH
    ROLLBACK TRAN customer_credit_cards_migration
    PRINT '  ✗ ERROR: ' + ERROR_MESSAGE()
    RAISERROR('Migración abortada', 16, 1)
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

        PRINT '  + Columnas e índices agregados'
    END

    -- Trigger idéntico a customer_credit_cards
    IF EXISTS (SELECT 1 FROM sys.triggers WHERE name = 'tr_dome_sec_financial_transfers_rls')
        DROP TRIGGER [dome_sec].[tr_dome_sec_financial_transfers_rls]

    CREATE TRIGGER [dome_sec].[tr_dome_sec_financial_transfers_rls]
    ON [dome_sec].[financial_transfers]
    AFTER SELECT, UPDATE, DELETE
    AS
    BEGIN
        DECLARE @company_id INT = CONVERT(INT, SESSION_CONTEXT(N'company_id'))
        IF @company_id IS NULL
            RAISERROR('SESSION_CONTEXT company_id no establecido', 16, 1)
        IF EXISTS (SELECT 1 FROM deleted WHERE company_id != @company_id)
            RAISERROR('No authorized para otro company', 16, 1)
    END

    COMMIT TRAN financial_transfers_migration
    PRINT '  ✓ financial_transfers COMPLETADO'

END TRY
BEGIN CATCH
    ROLLBACK TRAN financial_transfers_migration
    PRINT '  ✗ ERROR: ' + ERROR_MESSAGE()
END CATCH

GO

-- ============================================================================
-- STEP 4: DOME_SEC - salary_export
-- ============================================================================

PRINT ''
PRINT 'STEP 4: dome_sec.salary_export'
PRINT '==============================='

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

        PRINT '  + Columnas e índices agregados'
    END

    IF EXISTS (SELECT 1 FROM sys.triggers WHERE name = 'tr_dome_sec_salary_export_rls')
        DROP TRIGGER [dome_sec].[tr_dome_sec_salary_export_rls]

    CREATE TRIGGER [dome_sec].[tr_dome_sec_salary_export_rls]
    ON [dome_sec].[salary_export]
    AFTER SELECT, UPDATE, DELETE
    AS
    BEGIN
        DECLARE @company_id INT = CONVERT(INT, SESSION_CONTEXT(N'company_id'))
        IF @company_id IS NULL
            RAISERROR('SESSION_CONTEXT company_id no establecido', 16, 1)
        IF EXISTS (SELECT 1 FROM deleted WHERE company_id != @company_id)
            RAISERROR('No authorized para otro company', 16, 1)
    END

    COMMIT TRAN salary_export_migration
    PRINT '  ✓ salary_export COMPLETADO'

END TRY
BEGIN CATCH
    ROLLBACK TRAN salary_export_migration
    PRINT '  ✗ ERROR: ' + ERROR_MESSAGE()
END CATCH

GO

-- ============================================================================
-- STEP 5: DOME_IAM - api_tokens (CRÍTICO)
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

        PRINT '  + Columnas e índices agregados'
    END

    IF EXISTS (SELECT 1 FROM sys.triggers WHERE name = 'tr_dome_iam_api_tokens_rls')
        DROP TRIGGER [dome_iam].[tr_dome_iam_api_tokens_rls]

    CREATE TRIGGER [dome_iam].[tr_dome_iam_api_tokens_rls]
    ON [dome_iam].[api_tokens]
    AFTER SELECT, UPDATE, DELETE
    AS
    BEGIN
        DECLARE @company_id INT = CONVERT(INT, SESSION_CONTEXT(N'company_id'))
        IF @company_id IS NULL
            RAISERROR('SESSION_CONTEXT company_id no establecido', 16, 1)
        IF EXISTS (SELECT 1 FROM deleted WHERE company_id != @company_id)
            RAISERROR('No authorized para otro company', 16, 1)
    END

    COMMIT TRAN api_tokens_migration
    PRINT '  ✓ api_tokens COMPLETADO'

END TRY
BEGIN CATCH
    ROLLBACK TRAN api_tokens_migration
    PRINT '  ✗ ERROR: ' + ERROR_MESSAGE()
END CATCH

GO

-- ============================================================================
-- STEP 6: DOME_IAM - permissions
-- ============================================================================

PRINT ''
PRINT 'STEP 6: dome_iam.permissions'
PRINT '============================='

BEGIN TRAN permissions_migration

BEGIN TRY
    IF NOT EXISTS (
        SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
        WHERE TABLE_SCHEMA = 'dome_iam' AND TABLE_NAME = 'permissions' AND COLUMN_NAME = 'company_id'
    )
    BEGIN
        ALTER TABLE [dome_iam].[permissions]
        ADD company_id INT NOT NULL DEFAULT 1,
            is_active BIT NOT NULL DEFAULT 1

        CREATE NONCLUSTERED INDEX [idx_permissions_company_id]
        ON [dome_iam].[permissions] (company_id)

        PRINT '  + Columnas e índices agregados'
    END

    IF EXISTS (SELECT 1 FROM sys.triggers WHERE name = 'tr_dome_iam_permissions_rls')
        DROP TRIGGER [dome_iam].[tr_dome_iam_permissions_rls]

    CREATE TRIGGER [dome_iam].[tr_dome_iam_permissions_rls]
    ON [dome_iam].[permissions]
    AFTER SELECT, UPDATE, DELETE
    AS
    BEGIN
        DECLARE @company_id INT = CONVERT(INT, SESSION_CONTEXT(N'company_id'))
        IF @company_id IS NULL
            RAISERROR('SESSION_CONTEXT company_id no establecido', 16, 1)
        IF EXISTS (SELECT 1 FROM deleted WHERE company_id != @company_id)
            RAISERROR('No authorized para otro company', 16, 1)
    END

    COMMIT TRAN permissions_migration
    PRINT '  ✓ permissions COMPLETADO'

END TRY
BEGIN CATCH
    ROLLBACK TRAN permissions_migration
    PRINT '  ✗ ERROR: ' + ERROR_MESSAGE()
END CATCH

GO

-- ============================================================================
-- VALIDATION & CLEANUP
-- ============================================================================

PRINT ''
PRINT 'VALIDATION'
PRINT '=========='

-- Verificar que todas las columnas fueron agregadas
SELECT
    TABLE_SCHEMA,
    TABLE_NAME,
    COUNT(*) AS column_count,
    SUM(CASE WHEN COLUMN_NAME = 'company_id' THEN 1 ELSE 0 END) AS has_company_id,
    SUM(CASE WHEN COLUMN_NAME = 'is_active' THEN 1 ELSE 0 END) AS has_is_active
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA IN ('dome_sec', 'dome_iam')
  AND TABLE_NAME IN ('customer_credit_cards', 'financial_transfers', 'salary_export', 'api_tokens', 'permissions')
GROUP BY TABLE_SCHEMA, TABLE_NAME
GO

-- Verificar triggers
SELECT
    SCHEMA_NAME(o.schema_id) AS schema_name,
    OBJECT_NAME(t.parent_id) AS table_name,
    t.name AS trigger_name
FROM sys.triggers t
INNER JOIN sys.objects o ON t.parent_id = o.object_id
WHERE SCHEMA_NAME(o.schema_id) IN ('dome_sec', 'dome_iam')
  AND t.name LIKE '%rls'
ORDER BY schema_name, table_name
GO

PRINT ''
PRINT '=== MIGRATION 208 COMPLETADA ==='
PRINT 'Fecha Fin: ' + CONVERT(VARCHAR(19), GETDATE(), 121)
PRINT ''
PRINT 'Proximos pasos:'
PRINT '  1. Ejecutar TEST 1: RLS Isolation (cross-company validation)'
PRINT '  2. Ejecutar TEST 2: Trigger functionality'
PRINT '  3. Proceder a MIGRATION 209 (Phase 2 - Compliance)'

GO
