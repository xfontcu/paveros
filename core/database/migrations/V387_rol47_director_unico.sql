/*
================================================================================
  PaverOS - Migracion V387 - ROL47 Director (rol unico nivel 7)
================================================================================
  Numero:      V387
  Nombre:      rol47_director_unico
  Fecha:       2026-05-20
  Autores:     Opus + Concilio (CISO/Arquitecto BD/CFO/DPO/QA/PM) - hilo #14
  ADR:         ADR-009 (rol Director unico - todos los privilegios)

  Decision del Director (2026-05-20):
    "El unico que tiene todos los privilegios soy yo."
    -> Crear rol Director security_level=7 con todos los permisos del catalogo.
    -> Desactivar mis assignments anteriores (ROL24 L5 + ROL46 L6).

  Cambios:
    1. INSERT dome_iam.roles ROL47 'Director' security_level=7
    2. INSERT 100 dome_iam.role_permissions (todos los permisos activos)
    3. INSERT box00_adn.staff_assignments del Director con ROL47
    4. UPDATE staff_assignments de Director: ROL24 y ROL46 -> is_active=0
       (NO DELETE: la tabla es system-versioned, audit trail preservado)

  Verificaciones post-migracion:
    - Director tiene exactamente 1 assignment activo (ROL47 L7)
    - ROL47 tiene 100 permisos asignados
    - dev-login filtro en auth.py:511 se ajusta a "security_level >= 5"
      (fuera de esta migracion, en codigo Python)

  Mini-dictamen Concilio:
    - CISO: 100 permisos = superficie alta, mitigado por audit hash-chain INV-016
    - Arquitecto BD: NO DELETE, solo is_active=0 (preserva historico temporal)
    - CFO: SoD violado por diseno - aceptable en desarrollo, revisar con operarios
    - DPO: ADR-009 obligatorio (redactado en paralelo)
    - QA: smoke test obligatorio post-V387 - JWT debe llevar ROL47 L7
    - PM: coherente con realidad operativa "unico admin real"
================================================================================
*/

SET XACT_ABORT ON;
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

BEGIN TRY
    BEGIN TRANSACTION;

    PRINT '==> V387 inicio';

    DECLARE @new_role_id        UNIQUEIDENTIFIER = NEWID();
    DECLARE @director_staff_id  UNIQUEIDENTIFIER = '006835F4-C0B3-4E04-A417-35DF295F1F5C';  -- box00_adn.staff.id (HR)
    DECLARE @director_user_id   UNIQUEIDENTIFIER = '6C044108-DF7E-4271-808F-0433735CF224';  -- dome_iam.users.id (IAM, para FKs created_by/modified_by)
    DECLARE @director_dept      UNIQUEIDENTIFIER = 'A8EE3DEA-0C1F-F111-BD93-3CE9F7C1ABEB';
    DECLARE @director_company   UNIQUEIDENTIFIER = '1960BF0D-541E-F111-BD92-3CE9F7C1ABEB';

    -- Guardia: el staff Director existe y esta activo
    IF NOT EXISTS (SELECT 1 FROM box00_adn.staff WHERE id=@director_staff_id AND is_active=1)
    BEGIN
        DECLARE @err_dsid VARCHAR(50) = CAST(@director_staff_id AS VARCHAR(50));
        DECLARE @err_msg NVARCHAR(500) = N'V387 ABORTADO: staff Director ' + @err_dsid + N' no existe o no esta activo.';
        RAISERROR(@err_msg, 16, 1);
        RETURN;
    END
    PRINT '   [OK] Guardia: staff Director activo';

    -- Guardia: ROL47 no debe existir todavia
    IF EXISTS (SELECT 1 FROM dome_iam.roles WHERE role_code='ROL47')
    BEGIN
        RAISERROR('V387 ABORTADO: ROL47 ya existe. Posible re-ejecucion.', 16, 1);
        RETURN;
    END
    PRINT '   [OK] Guardia: ROL47 libre';

    -- 0. Ampliar CHECK constraint security_level de 1-6 a 1-7 (para permitir ROL47 L7)
    --    Necesario porque ADR-009 especifica L7 como nivel del Director (superior a L6 Gestion IT).
    IF EXISTS (SELECT 1 FROM sys.check_constraints WHERE name='ck_roles_security_level')
    BEGIN
        ALTER TABLE dome_iam.roles DROP CONSTRAINT ck_roles_security_level;
        PRINT '   [OK] DROP ck_roles_security_level (range 1-6)';
    END
    ALTER TABLE dome_iam.roles WITH CHECK ADD CONSTRAINT ck_roles_security_level
        CHECK (security_level >= 1 AND security_level <= 7);
    PRINT '   [OK] ADD ck_roles_security_level (range 1-7) trusted';

    -- 1. INSERT rol ROL47 Director security_level=7
    INSERT INTO dome_iam.roles
        (id, role_code, role_name, security_level, description,
         created_at, created_by, modified_at, modified_by, is_active)
    VALUES
        (@new_role_id, 'ROL47', 'Director', 7,
         N'Rol unico del Director Xavier Fontcuberta. Todos los privilegios. ADR-009 (2026-05-20). Revisar cuando entren operarios reales y SoD sea exigible.',
         SYSDATETIME(), @director_user_id,
         SYSDATETIME(), @director_user_id,
         1);
    PRINT '   [OK] INSERT dome_iam.roles ROL47 (id=' + CAST(@new_role_id AS VARCHAR(50)) + ')';

    -- 2. INSERT role_permissions: TODOS los permisos activos del catalogo
    DECLARE @perm_count INT;
    INSERT INTO dome_iam.role_permissions
        (id, role_id, permission_id, assigned_at, assigned_by)
    SELECT NEWID(), @new_role_id, p.id, SYSDATETIME(), @director_user_id
    FROM dome_iam.permissions p
    WHERE p.is_active = 1;
    SET @perm_count = @@ROWCOUNT;
    PRINT '   [OK] INSERT role_permissions: ' + CAST(@perm_count AS VARCHAR(10)) + ' permisos asignados a ROL47';

    IF @perm_count <> 100
    BEGIN
        RAISERROR('V387 ABORTADO: esperaba 100 permisos, insertados %d. Revisar dome_iam.permissions.', 16, 1, @perm_count);
        RETURN;
    END

    -- 3. INSERT staff_assignment del Director con ROL47
    INSERT INTO box00_adn.staff_assignments
        (staff_id, department_id, role_id, company_id, home_company_id, working_company_id,
         valid_from, is_primary, is_active, assignment_type,
         created_by, modified_by, notes)
    VALUES
        (@director_staff_id, @director_dept, @new_role_id, @director_company,
         @director_company, @director_company,
         CAST(GETDATE() AS DATE), 1, 1, 'permanent',
         @director_user_id, @director_user_id,
         N'Asignacion unica del Director - V387/ADR-009 (2026-05-20)');
    PRINT '   [OK] INSERT staff_assignments Director <- ROL47';

    -- 4. Desactivar assignments anteriores del Director (ROL24, ROL46)
    DECLARE @desactivados INT;
    UPDATE sa
    SET is_active = 0,
        modified_at = SYSDATETIME(),
        modified_by = @director_user_id,
        notes = ISNULL(sa.notes, N'') + N' | desactivado por V387 (ADR-009 rol unico Director)'
    FROM box00_adn.staff_assignments sa
    JOIN dome_iam.roles r ON r.id = sa.role_id
    WHERE sa.staff_id = @director_staff_id
      AND sa.is_active = 1
      AND r.role_code IN ('ROL24', 'ROL46');
    SET @desactivados = @@ROWCOUNT;
    PRINT '   [OK] Desactivados ' + CAST(@desactivados AS VARCHAR(10)) + ' assignments antiguos del Director (ROL24, ROL46)';

    IF @desactivados < 1
    BEGIN
        RAISERROR('V387 ABORTADO: no se desactivo ningun assignment antiguo (esperaba 2). Estado BD inconsistente.', 16, 1);
        RETURN;
    END

    -- Verificacion final: Director tiene exactamente 1 assignment activo y es ROL47
    DECLARE @director_active_roles INT, @director_role_code VARCHAR(10), @director_level INT;
    SELECT @director_active_roles = COUNT(*) FROM box00_adn.staff_assignments
     WHERE staff_id=@director_staff_id AND is_active=1;
    SELECT TOP 1 @director_role_code=r.role_code, @director_level=r.security_level
    FROM box00_adn.staff_assignments sa JOIN dome_iam.roles r ON r.id=sa.role_id
    WHERE sa.staff_id=@director_staff_id AND sa.is_active=1;

    IF @director_active_roles <> 1 OR @director_role_code <> 'ROL47' OR @director_level <> 7
    BEGIN
        RAISERROR('V387 ABORTADO: verificacion final FALLIDA. active=%d code=%s level=%d (esperaba 1/ROL47/7).',
                  16, 1, @director_active_roles, @director_role_code, @director_level);
        RETURN;
    END
    PRINT '   [OK] Verificacion final: Director con 1 unico assignment ROL47 L7';

    -- Registrar V387 en migration_history
    IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE script_name LIKE 'V387%')
    BEGIN
        INSERT INTO dbo.migration_history
            (version, script_name, applied_by, applied_at, success, checksum)
        VALUES
            ('387',
             'V387_rol47_director_unico.sql',
             SYSTEM_USER,
             SYSDATETIME(),
             1,
             CONVERT(VARCHAR(64), HASHBYTES('SHA2_256', 'V387_rol47_director_2026-05-20'), 2));
        PRINT '   [OK] Registrada en migration_history';
    END
    ELSE PRINT '   [SKIP] V387 ya registrada';

    COMMIT TRANSACTION;
    PRINT '';
    PRINT '==> V387 COMPLETADA';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '';
    PRINT '==> V387 FALLIDA. Error: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO

-- Smoke test post-commit: invariantes siguen 59/61 PASS (no regresion)
PRINT '';
PRINT '==> Smoke test invariantes (debe seguir 59/61):';
EXEC dbo.sp_check_all_invariants;
GO
