-- Migration 220: RBAC SP Transaction Fix
-- Fecha: 2026-05-05
-- Propósito: Mover validaciones DENTRO de BEGIN TRANSACTION en SPs CREATE/UPDATE/DELETE
-- Esto resuelve el error: "No se puede revertir THROW. No se encuentra ninguna transacción"
-- Impacto: 0 datos perdidos, solo fix de SPs rotos

SET NOCOUNT ON;
GO

-- ============================================================================
-- PARTE 1: DROP SPs antiguos
-- ============================================================================
DROP PROCEDURE IF EXISTS dome_iam.sp_create_company_role;
DROP PROCEDURE IF EXISTS dome_iam.sp_update_company_role;
DROP PROCEDURE IF EXISTS dome_iam.sp_delete_company_role;
GO

-- ============================================================================
-- PARTE 2: CREATE SP CORREGIDO
-- ============================================================================
CREATE PROCEDURE dome_iam.sp_create_company_role
    @RoleName NVARCHAR(100),
    @Tier TINYINT,
    @CompanyId UNIQUEIDENTIFIER,
    @Description NVARCHAR(500) = NULL,
    @CreatedBy UNIQUEIDENTIFIER = NULL
AS
BEGIN
    SET NOCOUNT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        -- Validaciones DENTRO de transacción
        IF ISNULL(@RoleName, '') = ''
            THROW 50001, 'RoleName es requerido', 1;

        IF @Tier < 0 OR @Tier > 100
            THROW 50002, 'Tier debe estar entre 0 y 100', 1;

        IF NOT EXISTS (SELECT 1 FROM box00_adn.companies WHERE id = @CompanyId AND is_active = 1)
            THROW 50010, 'CompanyId invalido o no activo', 1;

        DECLARE @NewRoleId UNIQUEIDENTIFIER = NEWID();
        DECLARE @RoleCode VARCHAR(10) = SUBSTRING(REPLACE(@RoleName, ' ', ''), 1, 10);
        DECLARE @Now DATETIME2 = SYSDATETIME();

        INSERT INTO dome_iam.roles (id, role_code, role_name, security_level, description, created_at, created_by, modified_at, modified_by, is_active)
        VALUES (
            @NewRoleId,
            @RoleCode,
            @RoleName,
            @Tier,
            @Description,
            @Now,
            ISNULL(@CreatedBy, @NewRoleId),
            @Now,
            ISNULL(@CreatedBy, @NewRoleId),
            1
        );

        INSERT INTO dome_iam.company_roles (company_id, role_id)
        VALUES (@CompanyId, @NewRoleId);

        COMMIT TRANSACTION;

        SELECT
            @NewRoleId AS role_id,
            @RoleName AS role_name,
            @Tier AS tier,
            @CompanyId AS company_id,
            @Now AS created_at;

    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

-- ============================================================================
-- PARTE 3: UPDATE SP CORREGIDO
-- ============================================================================
CREATE PROCEDURE dome_iam.sp_update_company_role
    @RoleId UNIQUEIDENTIFIER,
    @RoleName NVARCHAR(100),
    @Tier TINYINT,
    @CompanyId UNIQUEIDENTIFIER,
    @Description NVARCHAR(500) = NULL,
    @ModifiedBy UNIQUEIDENTIFIER = NULL
AS
BEGIN
    SET NOCOUNT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        -- Validaciones DENTRO de transacción
        IF ISNULL(@RoleName, '') = ''
            THROW 50001, 'RoleName es requerido', 1;

        IF @Tier < 0 OR @Tier > 100
            THROW 50002, 'Tier debe estar entre 0 y 100', 1;

        IF NOT EXISTS (SELECT 1 FROM dome_iam.roles WHERE id = @RoleId AND is_active = 1)
            THROW 50011, 'Role no encontrado o inactivo', 1;

        IF NOT EXISTS (SELECT 1 FROM dome_iam.company_roles WHERE role_id = @RoleId AND company_id = @CompanyId)
            THROW 50012, 'Role no pertenece a esta company', 1;

        DECLARE @Now DATETIME2 = SYSDATETIME();

        UPDATE dome_iam.roles
        SET
            role_name = @RoleName,
            security_level = @Tier,
            description = @Description,
            modified_at = @Now,
            modified_by = ISNULL(@ModifiedBy, SYSTEM_USER)
        WHERE id = @RoleId;

        COMMIT TRANSACTION;

        SELECT
            @RoleId AS role_id,
            @RoleName AS role_name,
            @Tier AS tier,
            @CompanyId AS company_id,
            @Now AS modified_at;

    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

-- ============================================================================
-- PARTE 4: DELETE SP CORREGIDO (soft delete)
-- ============================================================================
CREATE PROCEDURE dome_iam.sp_delete_company_role
    @RoleId UNIQUEIDENTIFIER,
    @CompanyId UNIQUEIDENTIFIER
AS
BEGIN
    SET NOCOUNT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        -- Validaciones DENTRO de transacción
        IF NOT EXISTS (SELECT 1 FROM dome_iam.roles WHERE id = @RoleId)
            THROW 50011, 'Role no encontrado', 1;

        IF NOT EXISTS (SELECT 1 FROM dome_iam.company_roles WHERE role_id = @RoleId AND company_id = @CompanyId)
            THROW 50012, 'Role no pertenece a esta company', 1;

        DECLARE @Now DATETIME2 = SYSDATETIME();

        -- Soft delete: is_active = 0
        UPDATE dome_iam.roles
        SET
            is_active = 0,
            modified_at = @Now,
            modified_by = SYSTEM_USER
        WHERE id = @RoleId;

        COMMIT TRANSACTION;

        SELECT
            @RoleId AS role_id,
            'Soft deleted' AS status;

    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

-- ============================================================================
-- VERIFICACIÓN
-- ============================================================================
PRINT '[OK] Migration 220: RBAC SP Transaction Fix - DEPLOYED';
PRINT 'Stored Procedures corregidos:';
PRINT '  - sp_create_company_role (validaciones en transacción)';
PRINT '  - sp_update_company_role (validaciones en transacción)';
PRINT '  - sp_delete_company_role (validaciones en transacción)';
GO
