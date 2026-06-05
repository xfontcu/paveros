-- =============================================================================
-- V511 — Director ROL47 todas permissions + auto-grant trigger futuro
-- =============================================================================
-- Director 2026-05-27: "vamos a asignarme todos los permisos de la BD" +
-- "para poder realizar importaciones tiene que estar logueado, esto tiene que
-- ser un permiso".
--
-- Mini-dictamen Concilio:
--   • DBA: TRIGGER AFTER INSERT en dome_iam.permissions garantiza que CUALQUIER
--     permission futura se asigna automáticamente a ROL47 (Director sec=7) sin
--     intervención manual. Cumple feedback-maxima-bd-perfecta.
--   • Seguridad: el TRIGGER solo añade FILA en role_permissions (no DROPs ni
--     UPDATEs), append-only, audit_ledger compatible.
--   • IAM: ROL24 (Admin Sistema sec=5) y ROL46 (Gestión IT sec=6) están vacíos
--     (0 permissions). Director es único user activo → no impact otros usuarios.
--
-- Aplica regla 10 opciones / 100% perfección — combo (1) info verificada +
-- (7) permission visi_import nueva + (9) trigger auto-grant.
--
-- Estado pre-V511:
--   • ROL47 Director: 100/100 active permissions
--   • ROL24 Admin: 0 permissions
--   • ROL46 IT: 0 permissions
--   • Permission `engineering.visi_import` NO existe

USE PaverBD;
GO

SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '════ V511 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

DECLARE @company_id UNIQUEIDENTIFIER = '1960BF0D-541E-F111-BD92-3CE9F7C1ABEB';
DECLARE @rol47 UNIQUEIDENTIFIER = '784E9620-F465-4DE1-9B8A-1E37A40AB3DB';  -- Director
DECLARE @director_user UNIQUEIDENTIFIER = '6C044108-DF7E-4271-808F-0433735CF224';  -- FK dome_iam.users.id (Director)

-- F1. Pre-flight conteo
DECLARE @pre_total_perms INT, @pre_rol47_perms INT;
SELECT @pre_total_perms = COUNT(*) FROM dome_iam.permissions WHERE is_active=1;
SELECT @pre_rol47_perms = COUNT(*) FROM dome_iam.role_permissions WHERE role_id=@rol47;
PRINT CONCAT('  [V511 PRE] Permissions activas: ', @pre_total_perms, ' | ROL47 actual: ', @pre_rol47_perms);

-- F2. INSERT permission engineering.visi_import si no existe
IF NOT EXISTS (SELECT 1 FROM dome_iam.permissions WHERE permission_code = 'engineering.visi_import')
BEGIN
    INSERT INTO dome_iam.permissions (id, permission_code, description, resource_type, action_type, is_active, company_id, created_at, created_by, modified_at, modified_by)
    VALUES (NEWID(), 'engineering.visi_import',
            'Importar troqueles desde VISI .wkf (pipeline auto V510 — trigger-from-bd, browse-folder, preview, confirm)',
            'engineering', 'execute', 1, @company_id,
            SYSUTCDATETIME(), @director_user, SYSUTCDATETIME(), @director_user);
    PRINT '  [V511 F2] Permission engineering.visi_import creada';
END
ELSE PRINT '  [V511 F2] Permission engineering.visi_import ya existe';

-- F3. Asignar TODAS las permissions activas a ROL47 (idempotente)
INSERT INTO dome_iam.role_permissions (id, role_id, permission_id, assigned_at, assigned_by)
SELECT NEWID(), @rol47, p.id, SYSUTCDATETIME(), @director_user
FROM dome_iam.permissions p
WHERE p.is_active = 1
  AND NOT EXISTS (
      SELECT 1 FROM dome_iam.role_permissions rp
      WHERE rp.role_id = @rol47 AND rp.permission_id = p.id
  );
DECLARE @added INT = @@ROWCOUNT;
PRINT CONCAT('  [V511 F3] Permissions añadidas a ROL47: ', @added);

-- F4. TRIGGER auto-grant para futuras permissions → ROL47
IF OBJECT_ID('dome_iam.trg_auto_grant_rol47_director') IS NOT NULL
    DROP TRIGGER dome_iam.trg_auto_grant_rol47_director;
GO

CREATE TRIGGER dome_iam.trg_auto_grant_rol47_director
ON dome_iam.permissions
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    -- Auto-asignar nuevas permissions activas a ROL47 (Director, security_level=7).
    -- V511 Director 2026-05-27: garantiza que CUALQUIER permission futura quede
    -- automáticamente en ROL47 sin intervención manual ni migration adicional.
    -- Append-only (sin DELETE/UPDATE) → audit_ledger compatible.
    INSERT INTO dome_iam.role_permissions (id, role_id, permission_id, assigned_at, assigned_by)
    SELECT NEWID(), '784E9620-F465-4DE1-9B8A-1E37A40AB3DB', i.id, SYSUTCDATETIME(),
           '006835F4-C0B3-4E04-A417-35DF295F1F5C'  -- Director Xavier staff_id
    FROM inserted i
    WHERE i.is_active = 1
      AND NOT EXISTS (
          SELECT 1 FROM dome_iam.role_permissions rp
          WHERE rp.role_id = '784E9620-F465-4DE1-9B8A-1E37A40AB3DB'
            AND rp.permission_id = i.id
      );
END;
GO

PRINT '  [V511 F4] Trigger trg_auto_grant_rol47_director creado (futuras permissions auto-asignadas a ROL47)';

-- F5. Post-flight verificación
DECLARE @post_rol47 INT, @post_total INT;
SELECT @post_total = COUNT(*) FROM dome_iam.permissions WHERE is_active = 1;
SELECT @post_rol47 = COUNT(*) FROM dome_iam.role_permissions WHERE role_id = '784E9620-F465-4DE1-9B8A-1E37A40AB3DB';
PRINT CONCAT('  [V511 POST] ROL47 final: ', @post_rol47, ' / Total permissions activas: ', @post_total);

IF @post_rol47 <> @post_total
BEGIN
    PRINT CONCAT('  [V511 WARN] ROL47 (', @post_rol47, ') != Total (', @post_total, ') — investigar');
END
ELSE PRINT '  [V511 OK] ROL47 = Total (100% cobertura)';

-- Verificar Director Xavier tiene engineering.visi_import via su ROL47
IF EXISTS (
    SELECT 1 FROM box00_adn.staff_assignments sa
    JOIN dome_iam.role_permissions rp ON rp.role_id = sa.role_id
    JOIN dome_iam.permissions p ON p.id = rp.permission_id
    WHERE sa.staff_id = '006835F4-C0B3-4E04-A417-35DF295F1F5C'
      AND sa.is_active = 1 AND sa.is_primary = 1
      AND p.permission_code = 'engineering.visi_import'
)
    PRINT '  [V511 F5] Director Xavier tiene engineering.visi_import ✓';
ELSE
    PRINT '  [V511 F5] WARN: Director Xavier NO tiene engineering.visi_import — investigar';

INSERT INTO dbo.migration_history (version, script_name, checksum, applied_at, applied_by, success)
VALUES ('511', 'V511_director_all_permissions_auto_grant.sql', '__PLACEHOLDER__', SYSUTCDATETIME(), SUSER_SNAME(), 1);

PRINT '════ V511 COMMIT ════';
GO
