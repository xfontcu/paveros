-- =============================================================================
--  V676 - Fix dome_iam.roles_backup_v671: heap + missing MS_Description
--  2026-06-02 - Sonnet equipo PaverOS - cierre 2 INV violations residuales
--
--  Causa raiz:
--    V671_auth_3_capas_sprint1_base.sql creo una tabla snapshot
--    "dome_iam.roles_backup_v671" sin PRIMARY KEY (heap) y sin MS_Description.
--    Esto viola:
--      - INV-NO-HEAP   (tablas con filas y sin clustered index/PK)
--      - INV-DOC-100   (MS_Description en cada tabla user)
--
--    La tabla es un snapshot de dome_iam.roles tomado pre-migracion. No es
--    legacy-exempt porque V671 es reciente (mismo dia que esta sesion).
--
--  Fix de raiz:
--    1. CREATE UNIQUE CLUSTERED INDEX IX_roles_backup_v671_id ON (id)
--       (id ya UNIQUE en la tabla origen; promoverlo a clustered es la
--        operacion atomica que convierte el heap en B-tree.)
--    2. EXEC sp_addextendedproperty MS_Description con texto canonico.
--
--  Para aplicar:
--    sqlcmd -S (local) -d PaverBD -E -i V676_fix_roles_backup_v671_heap_msdesc.sql
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '-- V676 Fix roles_backup_v671 heap + msdesc -----------------------------';
PRINT '   Inicio: ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 126);
GO

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'676')
BEGIN
    PRINT '   V676 ya aplicada previamente. Saltando.';
    SET NOEXEC ON;
END
GO

-- =============================================================================
-- 1. UNIQUE CLUSTERED INDEX en columna id (convierte heap en B-tree)
-- =============================================================================
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID('dome_iam.roles_backup_v671')
      AND name = 'IX_roles_backup_v671_id'
)
BEGIN
    BEGIN TRY
        CREATE UNIQUE CLUSTERED INDEX IX_roles_backup_v671_id
            ON dome_iam.roles_backup_v671 (id)
            WITH (DATA_COMPRESSION = PAGE);
        PRINT '   [OK] UNIQUE CLUSTERED INDEX IX_roles_backup_v671_id creado.';
    END TRY
    BEGIN CATCH
        PRINT '   [WARN] CLUSTERED INDEX fallo (posible duplicados en id?): ' + ERROR_MESSAGE();
        -- Si hay duplicados id, intentar NON-UNIQUE clustered como fallback
        CREATE CLUSTERED INDEX IX_roles_backup_v671_id
            ON dome_iam.roles_backup_v671 (id, backup_taken_at)
            WITH (DATA_COMPRESSION = PAGE);
        PRINT '   [OK] Fallback CLUSTERED INDEX no unique creado (id + backup_taken_at).';
    END CATCH
END
ELSE
    PRINT '   [SKIP] IX_roles_backup_v671_id ya existe.';
GO

-- =============================================================================
-- 2. MS_Description tabla
-- =============================================================================
IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties
    WHERE major_id = OBJECT_ID('dome_iam.roles_backup_v671')
      AND minor_id = 0 AND name = 'MS_Description'
)
BEGIN
    EXEC sys.sp_addextendedproperty
        @name = N'MS_Description',
        @value = N'V671 ADR auth 3 capas: snapshot tabla dome_iam.roles tomado pre-migracion auth_3_capas_sprint1. Retencion para rollback emergencia hasta validar Sprint2. Clustered index sobre id anadido en V676 (originalmente creada como heap por V671).',
        @level0type = N'SCHEMA', @level0name = N'dome_iam',
        @level1type = N'TABLE',  @level1name = N'roles_backup_v671';
    PRINT '   [OK] MS_Description anadida a dome_iam.roles_backup_v671.';
END
ELSE
    PRINT '   [SKIP] MS_Description ya existe.';
GO

-- =============================================================================
-- 3. dbo.migration_history
-- =============================================================================
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '676')
BEGIN
    INSERT INTO dbo.migration_history
        (version, script_name, checksum, applied_by, applied_at, success,
         created_at, created_by, modified_at, modified_by)
    VALUES
        ('676', 'V676_fix_roles_backup_v671_heap_msdesc.sql', '__V676_AUTO__',
         SUSER_SNAME(), SYSUTCDATETIME(), 1,
         SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
    PRINT '   [OK] migration_history V676 insertada.';
END
ELSE
    PRINT '   [SKIP] migration_history V676 ya existe.';
GO

SET NOEXEC OFF;
GO

PRINT '-- V676 DONE - heap + MS_Description resueltos --------------------------';
GO
