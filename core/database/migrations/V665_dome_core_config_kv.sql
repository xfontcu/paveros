-- =============================================================================
--  V665 - dome_core.config_kv tabla generica clave-valor (sistema global)
--
--  Contexto: V663 D1-D6 defaults Concilio falla porque config_kv NO existe.
--  V662 no la creo. Esta tabla es config sistema (NO RLS company - global).
--
--  Para aplicar:
--    sqlcmd -S '(local)' -d PaverBD -E -i V665_dome_core_config_kv.sql
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '-- V665 dome_core.config_kv -----------------------------------------------';
PRINT '   Inicio: ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 126);
GO

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'665')
BEGIN
    PRINT '   V665 ya aplicada. Saltando.';
    SET NOEXEC ON;
END
GO

-- =============================================================================
-- 1. dome_core.config_kv (global system config)
-- =============================================================================
IF NOT EXISTS (
    SELECT 1 FROM sys.tables t JOIN sys.schemas s ON s.schema_id = t.schema_id
    WHERE s.name = 'dome_core' AND t.name = 'config_kv'
)
BEGIN
    CREATE TABLE dome_core.config_kv (
        [key]        NVARCHAR(128) NOT NULL
            CONSTRAINT PK_dome_core_config_kv PRIMARY KEY CLUSTERED,
        [value]      NVARCHAR(MAX) NOT NULL,
        category     NVARCHAR(40)  NULL,
        description  NVARCHAR(500) NULL,
        is_secret    BIT NOT NULL CONSTRAINT DF_dckv_is_secret DEFAULT (0),
        created_at   DATETIME2(7) NOT NULL CONSTRAINT DF_dckv_created_at DEFAULT (SYSUTCDATETIME()),
        created_by   NVARCHAR(128) NOT NULL CONSTRAINT DF_dckv_created_by DEFAULT (SUSER_SNAME()),
        modified_at  DATETIME2(7) NOT NULL CONSTRAINT DF_dckv_modified_at DEFAULT (SYSUTCDATETIME()),
        modified_by  NVARCHAR(128) NULL
    );
    PRINT '   [OK] dome_core.config_kv creada (sin RLS - config global sistema)';
END
ELSE
    PRINT '   [SKIP] dome_core.config_kv ya existe';
GO

-- MS_Description
IF NOT EXISTS (SELECT 1 FROM sys.extended_properties
               WHERE major_id = OBJECT_ID('dome_core.config_kv')
                 AND minor_id = 0 AND name = 'MS_Description')
    EXEC sys.sp_addextendedproperty
        @name = N'MS_Description',
        @value = N'V665: tabla clave-valor sistema global PaverOS. NO RLS - config compartida cross-empresa. Usada por V663+ para almacenar defaults Concilio (D1-D6 ADR-042), thresholds runtime, feature flags. is_secret=1 para valores que requieren cifrado app-level (NUNCA poner secrets aqui sin cifrar).',
        @level0type = N'SCHEMA', @level0name = N'dome_core',
        @level1type = N'TABLE',  @level1name = N'config_kv';
GO

-- Cutoff V661 si lo necesitamos guardar aqui retro (info histórica)
IF NOT EXISTS (SELECT 1 FROM dome_core.config_kv WHERE [key] = N'V661_apply_timestamp')
    INSERT INTO dome_core.config_kv ([key], [value], category, description)
    SELECT N'V661_apply_timestamp',
           CONVERT(NVARCHAR(30), applied_at, 126),
           N'migration_history',
           N'Cutoff legacy-exempt para INV-DMS-MESH-REPLICATED (ADR-042 PATRON-2)'
    FROM dbo.migration_history WHERE version = N'661';
GO

-- migration_history
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '665')
    INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success,
                                       created_at, created_by, modified_at, modified_by)
    VALUES ('665', 'V665_dome_core_config_kv.sql', '__V665_AUTO__',
            SUSER_SNAME(), SYSUTCDATETIME(), 1,
            SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO

SET NOEXEC OFF;
GO

PRINT '-- V665 DONE - dome_core.config_kv lista para V663 defaults D1-D6';
GO
