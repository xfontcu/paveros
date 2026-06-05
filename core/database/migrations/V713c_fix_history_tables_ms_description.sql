-- =============================================================================
--  V713c - Fix INV-DOC-100 (6 viol) — MS_Description history tables V712+V713b
--
--  Post-V712 + V713b apply detectado:
--    INV-DOC-100 6 violations (history tables creadas automaticamente por
--    SYSTEM_VERSIONING ON, NO heredan MS_Description del parent).
--
--  Tablas afectadas:
--    1. ops.maintenance_history_history
--    2. master.stop_types_history
--    3. master.reject_reasons_history
--    4. master.quality_dimensions_history
--    5. master.phase_types_history
--    6. master.gauges_history
--
--  Cero parches. Fix raiz: anadir MS_Desc a cada history table.
--
--  Author: Opus post-V713b apply
--  Date: 2026-06-03
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

USE PaverBD;
GO

PRINT '-- V713c fix INV-DOC-100 history tables -------------------------------';
DECLARE @apply BIT = 0;
DECLARE @dry NVARCHAR(20) = CASE WHEN @apply = 0 THEN 'DRY-RUN' ELSE 'APPLY REAL' END;
PRINT '   Modo: ' + @dry;

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '713c' AND success = 1)
BEGIN
    PRINT '   [SKIP] V713c ya aplicada.';
END
ELSE IF @apply = 0
BEGIN
    PRINT '   [DRY-RUN] Si @apply=1: MS_Description a 6 history tables';
END
ELSE
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION v713c;

        IF OBJECT_ID('ops.maintenance_history_history') IS NOT NULL
        AND NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id=OBJECT_ID('ops.maintenance_history_history') AND minor_id=0 AND name='MS_Description')
        BEGIN
            EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'History SYSTEM_VERSIONING de ops.maintenance_history. V712. Audit trail completo ejecuciones programa mantenimiento. Retencion segun PGO 50 anos.', @level0type=N'SCHEMA', @level0name=N'ops', @level1type=N'TABLE', @level1name=N'maintenance_history_history';
            PRINT '   [OK] MS_Desc ops.maintenance_history_history';
        END

        IF OBJECT_ID('master.stop_types_history') IS NOT NULL
        AND NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id=OBJECT_ID('master.stop_types_history') AND minor_id=0 AND name='MS_Description')
        BEGIN
            EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'History SYSTEM_VERSIONING master.stop_types. V713b. Audit trail catalogo paradas produccion.', @level0type=N'SCHEMA', @level0name=N'master', @level1type=N'TABLE', @level1name=N'stop_types_history';
            PRINT '   [OK] MS_Desc master.stop_types_history';
        END

        IF OBJECT_ID('master.reject_reasons_history') IS NOT NULL
        AND NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id=OBJECT_ID('master.reject_reasons_history') AND minor_id=0 AND name='MS_Description')
        BEGIN
            EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'History SYSTEM_VERSIONING master.reject_reasons. V713b. Audit trail catalogo motivos rechazo calidad.', @level0type=N'SCHEMA', @level0name=N'master', @level1type=N'TABLE', @level1name=N'reject_reasons_history';
            PRINT '   [OK] MS_Desc master.reject_reasons_history';
        END

        IF OBJECT_ID('master.quality_dimensions_history') IS NOT NULL
        AND NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id=OBJECT_ID('master.quality_dimensions_history') AND minor_id=0 AND name='MS_Description')
        BEGIN
            EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'History SYSTEM_VERSIONING master.quality_dimensions. V713b. Audit trail catalogo dimensiones inspeccion.', @level0type=N'SCHEMA', @level0name=N'master', @level1type=N'TABLE', @level1name=N'quality_dimensions_history';
            PRINT '   [OK] MS_Desc master.quality_dimensions_history';
        END

        IF OBJECT_ID('master.phase_types_history') IS NOT NULL
        AND NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id=OBJECT_ID('master.phase_types_history') AND minor_id=0 AND name='MS_Description')
        BEGIN
            EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'History SYSTEM_VERSIONING master.phase_types. V713b. Audit trail catalogo fases RRHH operario.', @level0type=N'SCHEMA', @level0name=N'master', @level1type=N'TABLE', @level1name=N'phase_types_history';
            PRINT '   [OK] MS_Desc master.phase_types_history';
        END

        IF OBJECT_ID('master.gauges_history') IS NOT NULL
        AND NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id=OBJECT_ID('master.gauges_history') AND minor_id=0 AND name='MS_Description')
        BEGIN
            EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'History SYSTEM_VERSIONING master.gauges. V713b. Audit trail catalogo galgas medicion + calibraciones.', @level0type=N'SCHEMA', @level0name=N'master', @level1type=N'TABLE', @level1name=N'gauges_history';
            PRINT '   [OK] MS_Desc master.gauges_history';
        END

        INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
        VALUES ('713c', 'V713c_fix_history_tables_ms_description.sql', '__V713c_FIX_DOC100__', SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());

        COMMIT TRANSACTION v713c;
        PRINT '   V713c APPLY OK';
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION v713c;
        PRINT '   V713c FAILED: ' + ERROR_MESSAGE();
        THROW;
    END CATCH
END
GO
