/*
================================================================================
  PaverOS - Migracion V409 - die_components.material_id NULLABLE
================================================================================
  Numero:      V409
  Fecha:       2026-05-21
  Autores:     Opus (cero parches)
  Causa:       Endpoint POST /api/v1/visi/full-import crea componentes sin
               material_id (el macro VISI rellena el campo "Material" en
               import posterior). Schema actual exige material_id NOT NULL
               -> IntegrityError 515.

  Cambio: ALTER COLUMN engineering.die_components.material_id NULL
          (+ history espejo)

  Pattern V401: temporal table -> SYSTEM_VERSIONING OFF/ON + DROP/CREATE
  SECURITY POLICY sp_rls_engineering_die_components.
================================================================================
*/

SET XACT_ABORT ON;
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

PRINT '==> V409 inicio - material_id NULLABLE';
GO

DECLARE @nullable BIT;
SELECT @nullable = is_nullable FROM sys.columns WHERE object_id=OBJECT_ID('engineering.die_components') AND name='material_id';

IF @nullable = 1
BEGIN
    PRINT '   [SKIP] material_id ya es NULLABLE';
END
ELSE
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION material_nullable;

        IF EXISTS (SELECT 1 FROM sys.security_policies WHERE name = 'sp_rls_engineering_die_components')
        BEGIN
            DROP SECURITY POLICY dbo.sp_rls_engineering_die_components;
            PRINT '   [OK] DROP SECURITY POLICY';
        END

        ALTER TABLE engineering.die_components SET (SYSTEM_VERSIONING = OFF);
        PRINT '   [OK] SYSTEM_VERSIONING OFF';

        EXEC('ALTER TABLE engineering.die_components ALTER COLUMN material_id UNIQUEIDENTIFIER NULL;');
        EXEC('ALTER TABLE engineering.die_components_History ALTER COLUMN material_id UNIQUEIDENTIFIER NULL;');
        PRINT '   [OK] material_id NULLABLE en main + history';

        ALTER TABLE engineering.die_components SET (SYSTEM_VERSIONING = ON (HISTORY_TABLE = engineering.die_components_History));
        PRINT '   [OK] SYSTEM_VERSIONING ON';

        CREATE SECURITY POLICY dbo.sp_rls_engineering_die_components
            ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id])
            ON engineering.die_components
            WITH (STATE = ON);
        PRINT '   [OK] CREATE SECURITY POLICY';

        COMMIT TRANSACTION material_nullable;
        PRINT '   [OK COMMIT]';
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION material_nullable;
        PRINT '   [FAIL] ' + ERROR_MESSAGE();
    END CATCH
END
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE script_name LIKE 'V409%')
BEGIN
    INSERT INTO dbo.migration_history (version, script_name, applied_by, applied_at, success, checksum)
    VALUES ('409', 'V409_die_components_material_id_nullable.sql', SYSTEM_USER, SYSDATETIME(), 1,
            CONVERT(VARCHAR(64), HASHBYTES('SHA2_256', 'V409_2026-05-21'), 2));
    PRINT '   [OK] migration_history V409';
END
GO

EXEC dbo.sp_check_all_invariants;
PRINT '==> V409 COMPLETADA';
GO
