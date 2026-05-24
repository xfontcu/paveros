-- =============================================================================
-- V380: Vista alias engineering.cam_programs_pew → engineering.cam_executions
-- =============================================================================
-- cam_integration.py:148 referencia engineering.cam_programs_pew (no existe).
-- La tabla real es engineering.cam_executions. Esta vista compat lo expone con
-- el nombre legacy esperado por el backend, sin parchear 13 líneas Python.
-- =============================================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'380')
BEGIN
    PRINT 'V380 ya aplicada. Saltando.';
    SET NOEXEC ON;
END
GO

CREATE OR ALTER VIEW engineering.cam_programs_pew AS
SELECT * FROM engineering.cam_executions;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties
    WHERE major_id = OBJECT_ID('engineering.cam_programs_pew') AND minor_id = 0 AND name = 'MS_Description'
)
    EXEC sys.sp_addextendedproperty
        @name=N'MS_Description',
        @value=N'V380: alias pasante de engineering.cam_executions. Compat para cam_integration.py (13 referencias). El nombre "_pew" es legacy del proyecto piezas-en-wire.',
        @level0type=N'SCHEMA', @level0name=N'engineering',
        @level1type=N'VIEW',   @level1name=N'cam_programs_pew';
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'380')
BEGIN
    INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, error_message, created_at, created_by, modified_at, modified_by)
    VALUES (N'380', N'V380_compat_view_cam_programs_pew.sql', N'SHA256_V380_CAM_ALIAS',
            SUSER_SNAME(), SYSUTCDATETIME(), 1, NULL,
            SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
    PRINT 'V380 OK: vista alias engineering.cam_programs_pew creada.';
END
GO

SET NOEXEC OFF;
GO
