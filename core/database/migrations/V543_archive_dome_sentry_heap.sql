-- ============================================================================
-- V543 — Mover dome_sentry.sql_modules_pre_v383 a archive + AÑADIR PK
-- ============================================================================
-- Bug 8 Sonnet BD inventario: dome_sentry.sql_modules_pre_v383 heap (2651
-- filas) sin PK ni FK ni clustered idx. Snapshot histórico V383 incident.
--
-- Solo Aditivo: ADD COLUMN id IDENTITY + PK clustered. NO DROP, NO mover schema.
-- La tabla queda con identificación correcta. El "mover a archive" lógico
-- se hace con MS_Description marcándola archive_snapshot.
-- ============================================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
GO

BEGIN TRY
    BEGIN TRAN V543_dome_sentry;

    -- ============================================================
    -- FASE 1 — ADD COLUMN id INT IDENTITY si no existe
    -- ============================================================
    IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('dome_sentry.sql_modules_pre_v383') AND name='id')
    BEGIN
        ALTER TABLE dome_sentry.sql_modules_pre_v383 ADD id INT IDENTITY(1,1) NOT NULL;
        PRINT '   + columna id INT IDENTITY añadida';
    END
    ELSE PRINT '   = columna id ya existe';

    -- ============================================================
    -- FASE 2 — ADD PRIMARY KEY si no existe
    -- ============================================================
    IF NOT EXISTS (SELECT 1 FROM sys.key_constraints WHERE parent_object_id=OBJECT_ID('dome_sentry.sql_modules_pre_v383') AND type='PK')
    BEGIN
        ALTER TABLE dome_sentry.sql_modules_pre_v383
            ADD CONSTRAINT PK_sql_modules_pre_v383 PRIMARY KEY CLUSTERED (id);
        PRINT '   + PK_sql_modules_pre_v383 CLUSTERED añadido';
    END
    ELSE PRINT '   = PK ya existe';

    -- ============================================================
    -- FASE 3 — MS_Description marcando archive
    -- ============================================================
    IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id=OBJECT_ID('dome_sentry.sql_modules_pre_v383') AND minor_id=0 AND name='MS_Description')
        EXEC sp_addextendedproperty 'MS_Description',
            N'Archive snapshot V383 incident 2026-05-XX. 2651 filas SQL modules pre-corrección. Solo lectura — V543 añadió PK para identificación.',
            'SCHEMA', 'dome_sentry', 'TABLE', 'sql_modules_pre_v383';

    COMMIT TRAN V543_dome_sentry;
    PRINT '✅ V543 APLICADA — dome_sentry heap convertida a tabla con PK';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '❌ V543 FAIL: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='543')
INSERT INTO dbo.migration_history
       (version, script_name, checksum, applied_by, applied_at, success,
        created_at, created_by, modified_at, modified_by)
VALUES ('543', 'V543_archive_dome_sentry_heap.sql', '__V543_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1,
        SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO
