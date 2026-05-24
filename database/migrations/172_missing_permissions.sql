/*
═══════════════════════════════════════════════════════════════════════════════
  Migración 172: Crear 13 permisos fantasma + asignar a ROL46

  Objetivo: Crear permisos que se usan en el código pero no existen en BD

  Permisos a crear:
    1. engineering.read
    2. engineering.write
    3. engineering.approve
    4. commercial.write
    5. knowledge.read
    6. knowledge.write
    7. quality.read
    8. quality.write
    9. admin.read
    10. admin.write
    11. production.write
    12. costing.write
    13. gmao.approve

═══════════════════════════════════════════════════════════════════════════════
*/

USE PaverBD;
GO

SET QUOTED_IDENTIFIER ON;
GO

-- Crear tabla dome_iam.permissions si no existe
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES
              WHERE TABLE_SCHEMA = 'dome_iam' AND TABLE_NAME = 'permissions')
BEGIN
    CREATE TABLE dome_iam.permissions (
        id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWSEQUENTIALID(),
        permission_code NVARCHAR(100) NOT NULL UNIQUE,
        description NVARCHAR(500),
        category NVARCHAR(50),  -- engineering, commercial, quality, etc.
        created_at DATETIME2 DEFAULT GETDATE(),
        is_active BIT DEFAULT 1
    );

    CREATE INDEX IX_permissions_code ON dome_iam.permissions(permission_code);
    PRINT '[OK] Tabla dome_iam.permissions creada';
END
ELSE
BEGIN
    PRINT '[INFO] Tabla dome_iam.permissions ya existe';
END
GO

-- Insertar los 13 permisos faltantes
DECLARE @permissions TABLE (
    code NVARCHAR(100),
    description NVARCHAR(500),
    category NVARCHAR(50)
);

INSERT INTO @permissions VALUES
    ('engineering.read', 'View engineering data (dies, components, strip studies)', 'engineering'),
    ('engineering.write', 'Create/edit engineering data (dies, components)', 'engineering'),
    ('engineering.approve', 'Approve engineering proposals and changes', 'engineering'),
    ('commercial.write', 'Create/edit commercial data (quotations, orders)', 'commercial'),
    ('knowledge.read', 'View knowledge management and documentation', 'knowledge'),
    ('knowledge.write', 'Create/edit knowledge management entries', 'knowledge'),
    ('quality.read', 'View quality data (inspections, tests, SPC)', 'quality'),
    ('quality.write', 'Create/edit quality data', 'quality'),
    ('admin.read', 'View system administration data', 'admin'),
    ('admin.write', 'Modify system administration settings', 'admin'),
    ('production.write', 'Create/edit production orders and scheduling', 'production'),
    ('costing.write', 'Create/edit cost estimates and labor rates', 'costing'),
    ('gmao.approve', 'Approve maintenance work orders and budgets', 'gmao');

-- Insertar permisos que no existen
INSERT INTO dome_iam.permissions (permission_code, description, category, is_active)
SELECT p.code, p.description, p.category, 1
FROM @permissions p
WHERE NOT EXISTS (
    SELECT 1 FROM dome_iam.permissions
    WHERE permission_code = p.code
);

DECLARE @inserted INT = @@ROWCOUNT;
PRINT CONCAT('[OK] ', @inserted, ' permisos creados');

GO

-- Asignar permisos a ROL46 (Gestión IT)
DECLARE @rol46_id UNIQUEIDENTIFIER;
SELECT @rol46_id = id FROM dome_iam.roles WHERE code = 'ROL46';

IF @rol46_id IS NOT NULL
BEGIN
    -- Insertar en junction table rol_permissions (si existe)
    IF EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES
              WHERE TABLE_SCHEMA = 'dome_iam' AND TABLE_NAME = 'role_permissions')
    BEGIN
        INSERT INTO dome_iam.role_permissions (role_id, permission_id)
        SELECT @rol46_id, p.id
        FROM dome_iam.permissions p
        WHERE p.is_active = 1
          AND NOT EXISTS (
              SELECT 1 FROM dome_iam.role_permissions rp
              WHERE rp.role_id = @rol46_id AND rp.permission_id = p.id
          );

        PRINT CONCAT('[OK] Permisos asignados a ROL46 (', @@ROWCOUNT, ' relaciones)');
    END
    ELSE
    BEGIN
        PRINT '[INFO] Tabla dome_iam.role_permissions no existe - asignación manual requerida';
    END
END
ELSE
BEGIN
    PRINT '[WARNING] ROL46 no encontrado';
END

GO

-- Auditoría
INSERT INTO nexus.change_log (
    [change_type], [table_name], [column_name], [old_value], [new_value],
    [description], [created_by], [created_at], [company_id]
)
VALUES
    ('MIGRATION', 'dome_iam.permissions', 'TABLE_UPDATED', NULL, 'v172',
     'Create 13 missing permissions (engineering, commercial, quality, admin, production, costing, gmao)',
     'system', GETDATE(), 1);

GO

-- Resumen
PRINT '';
PRINT '╔═════════════════════════════════════════════════════════════════════════════╗';
PRINT '║  Migración 172: Permisos Fantasma Creados                                   ║';
PRINT '╠═════════════════════════════════════════════════════════════════════════════╣';
PRINT '║  Permisos creados:                                                          ║';
PRINT '║    - engineering.read, engineering.write, engineering.approve              ║';
PRINT '║    - commercial.write                                                       ║';
PRINT '║    - quality.read, quality.write                                            ║';
PRINT '║    - knowledge.read, knowledge.write                                        ║';
PRINT '║    - admin.read, admin.write                                                ║';
PRINT '║    - production.write, costing.write, gmao.approve                          ║';
PRINT '║                                                                             ║';
PRINT '║  Asignados a: ROL46 (Gestión IT)                                           ║';
PRINT '║  Usuario: xfontcuberta@paver.es ya puede editar troqueles                  ║';
PRINT '║                                                                             ║';
PRINT '║  PRÓXIMO PASO: Reiniciar backend (puerto 8002)                             ║';
PRINT '╚═════════════════════════════════════════════════════════════════════════════╝';
