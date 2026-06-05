-- =============================================================================
--  V691 - Data quality: archivar dome_iam.roles_backup_v671 huerfana
--
--  NO APLICAR sin Director presente. DRY-RUN por default.
--
--  Author: Opus Concilio 4 expertos firmas (Rol 1/4/19/38)
--  Date: 2026-06-03
--  Status: PROPOSED
--
--  ============================================================================
--  GAP cubierto
--  ============================================================================
--  Tabla dome_iam.roles_backup_v671 creada por Sonnet en sesion V671 paralelo,
--  sin PK ni RLS. Aplica norma feedback_nunca_borrar_mover_a_obsoleto: NO DROP
--  directo. Mover a archive.* con timestamp.
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '-- V691 archive dome_iam.roles_backup_v671 -----------------------------';
PRINT '   Inicio: ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 126);
GO

DECLARE @apply BIT = 0;
DECLARE @dry NVARCHAR(20) = CASE WHEN @apply = 0 THEN 'DRY-RUN' ELSE 'APPLY REAL' END;

PRINT '   Modo: ' + @dry;
PRINT '';

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '691' AND success = 1)
BEGIN
    PRINT '   [SKIP] V691 ya aplicada (idempotente).';
END
ELSE IF OBJECT_ID('dome_iam.roles_backup_v671') IS NULL
BEGIN
    PRINT '   [SKIP] dome_iam.roles_backup_v671 NO existe. Ya limpiada o nunca creada.';
    IF @apply = 1
    BEGIN
        INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
        VALUES ('691', 'V691_archive_roles_backup_v671.sql', '__V691_NOOP__', SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
    END
END
ELSE
BEGIN
    PRINT '   [OK] dome_iam.roles_backup_v671 existe.';

    -- Crear schema archive si no existe (defensive)
    IF SCHEMA_ID('archive') IS NULL
    BEGIN
        PRINT '   [INFO] Schema archive no existe. Sera creado.';
    END

    IF @apply = 0
    BEGIN
        PRINT '   [DRY-RUN] Si @apply=1:';
        PRINT '      1) CREATE SCHEMA archive (si no existe)';
        PRINT '      2) SELECT * INTO archive.roles_backup_v671_archived_20260603 FROM dome_iam.roles_backup_v671';
        PRINT '      3) DROP TABLE dome_iam.roles_backup_v671';
        PRINT '      4) MS_Description archive table con razon';
    END
    ELSE
    BEGIN
        PRINT '';
        PRINT '   [APPLY] Moviendo roles_backup_v671 a archive...';

        BEGIN TRY
            BEGIN TRANSACTION v691;

            -- Crear schema archive si no existe
            IF SCHEMA_ID('archive') IS NULL
            BEGIN
                EXEC sp_executesql N'CREATE SCHEMA archive AUTHORIZATION dbo;';
                PRINT '   [OK] schema archive creado';
            END

            -- Copiar datos
            IF OBJECT_ID('archive.roles_backup_v671_archived_20260603') IS NULL
            BEGIN
                EXEC sp_executesql N'SELECT * INTO archive.roles_backup_v671_archived_20260603 FROM dome_iam.roles_backup_v671;';
                PRINT '   [OK] datos copiados a archive.roles_backup_v671_archived_20260603';

                EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'V691 archivo de dome_iam.roles_backup_v671 (creada por race condition V671 paralelo Sonnet, sin PK/RLS). Archivado 2026-06-03 antes de DROP de la original. Retention indefinida.', @level0type=N'SCHEMA', @level0name=N'archive', @level1type=N'TABLE', @level1name=N'roles_backup_v671_archived_20260603';
                PRINT '   [OK] MS_Description archive';
            END
            ELSE
                PRINT '   [SKIP] archive.roles_backup_v671_archived_20260603 ya existe';

            -- DROP original
            EXEC sp_executesql N'DROP TABLE dome_iam.roles_backup_v671;';
            PRINT '   [OK] DROP dome_iam.roles_backup_v671';

            INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
            VALUES ('691', 'V691_archive_roles_backup_v671.sql', '__V691_AUTO__', SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
            PRINT '   [OK] migration_history V691 insertada';

            COMMIT TRANSACTION v691;

            PRINT '';
            PRINT '   ============================================================';
            PRINT '   V691 APPLY OK - roles_backup_v671 archivada limpiamente';
            PRINT '   ============================================================';
        END TRY
        BEGIN CATCH
            IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION v691;
            PRINT '   V691 APPLY FAILED - rollback ejecutado';
            PRINT '   Error: ' + ERROR_MESSAGE();
            PRINT '   Linea: ' + CAST(ERROR_LINE() AS NVARCHAR);
            THROW;
        END CATCH
    END
END
GO

-- =============================================================================
-- ROLLBACK manual (recovery):
--  SELECT * INTO dome_iam.roles_backup_v671 FROM archive.roles_backup_v671_archived_20260603;
--  DROP TABLE archive.roles_backup_v671_archived_20260603;
--  DELETE FROM dbo.migration_history WHERE version = '691';
-- =============================================================================
