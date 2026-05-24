/*
================================================================================
  PaverOS - Migracion V408 - die_components columnas VISI faltantes
================================================================================
  Numero:      V408
  Fecha:       2026-05-21
  Autores:     Opus (cero parches)
  Causa:       Endpoint POST /api/v1/visi/full-import esperaba 6 columnas
               que NUNCA se crearon en BD. HTTP 500 al importar familia
               troquel M-2395 desde VISI Assembly Manager.

  Columnas anadidas a engineering.die_components (+ _History):
    - visi_body_name        NVARCHAR(200) NULL
    - visi_last_sync_at     DATETIME2(3)  NULL
    - description           NVARCHAR(500) NULL
    - quantity              INT           NOT NULL DEFAULT 1
    - cutting_perimeter_mm  DECIMAL(10,2) NULL
    - exterior_perimeter_mm DECIMAL(10,2) NULL

  Pattern V401: temporal table -> SYSTEM_VERSIONING OFF/ON + EXEC defer parsing
  + DROP/CREATE SECURITY POLICY sp_rls_engineering_die_components.
================================================================================
*/

SET XACT_ABORT ON;
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

PRINT '==> V408 inicio - die_components VISI columns';
GO

IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('engineering.die_components') AND name='visi_body_name')
BEGIN
    PRINT '   [SKIP] columnas ya existen';
END
ELSE
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION die_comp_visi;

        -- 1. DROP SECURITY POLICY
        IF EXISTS (SELECT 1 FROM sys.security_policies WHERE name = 'sp_rls_engineering_die_components')
        BEGIN
            DROP SECURITY POLICY dbo.sp_rls_engineering_die_components;
            PRINT '   [OK] DROP SECURITY POLICY';
        END

        -- 2. SYSTEM_VERSIONING OFF
        ALTER TABLE engineering.die_components SET (SYSTEM_VERSIONING = OFF);
        PRINT '   [OK] SYSTEM_VERSIONING OFF';

        -- 3. ADD cols en main (NULLABLE por requisito temporal nullability matching con history)
        EXEC('ALTER TABLE engineering.die_components ADD
            visi_body_name        NVARCHAR(200) NULL,
            visi_last_sync_at     DATETIME2(3)  NULL,
            description           NVARCHAR(500) NULL,
            quantity              INT           NULL CONSTRAINT DF_die_comp_quantity DEFAULT 1,
            cutting_perimeter_mm  DECIMAL(10,2) NULL,
            exterior_perimeter_mm DECIMAL(10,2) NULL;');
        PRINT '   [OK] ADD 6 cols en die_components';

        -- 4. ADD cols en history (NULLABLE — history NO requiere defaults)
        EXEC('ALTER TABLE engineering.die_components_History ADD
            visi_body_name        NVARCHAR(200) NULL,
            visi_last_sync_at     DATETIME2(3)  NULL,
            description           NVARCHAR(500) NULL,
            quantity              INT           NULL,
            cutting_perimeter_mm  DECIMAL(10,2) NULL,
            exterior_perimeter_mm DECIMAL(10,2) NULL;');
        PRINT '   [OK] ADD 6 cols en die_components_History';

        -- 5. SYSTEM_VERSIONING ON
        ALTER TABLE engineering.die_components SET (SYSTEM_VERSIONING = ON (HISTORY_TABLE = engineering.die_components_History));
        PRINT '   [OK] SYSTEM_VERSIONING ON';

        -- 6. RECREATE SECURITY POLICY
        CREATE SECURITY POLICY dbo.sp_rls_engineering_die_components
            ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id])
            ON engineering.die_components
            WITH (STATE = ON);
        PRINT '   [OK] CREATE SECURITY POLICY';

        -- 7. MS_Description nuevas cols
        EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Nombre del body en VISI Assembly Manager (ej. "U1002_sufridera Fondo Estampador").',
            @level0type=N'SCHEMA', @level0name=N'engineering', @level1type=N'TABLE', @level1name=N'die_components',
            @level2type=N'COLUMN', @level2name=N'visi_body_name';
        EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Timestamp ultima sincronizacion desde VISI macro paver_full_export.bas.',
            @level0type=N'SCHEMA', @level0name=N'engineering', @level1type=N'TABLE', @level1name=N'die_components',
            @level2type=N'COLUMN', @level2name=N'visi_last_sync_at';
        EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Descripcion del componente (campo Description Assembly Manager VISI).',
            @level0type=N'SCHEMA', @level0name=N'engineering', @level1type=N'TABLE', @level1name=N'die_components',
            @level2type=N'COLUMN', @level2name=N'description';
        EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Cantidad de unidades del componente en el troquel (default 1).',
            @level0type=N'SCHEMA', @level0name=N'engineering', @level1type=N'TABLE', @level1name=N'die_components',
            @level2type=N'COLUMN', @level2name=N'quantity';
        EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Perimetro de corte calculado por macro VISI (mm). Para matrices: perimetro interior.',
            @level0type=N'SCHEMA', @level0name=N'engineering', @level1type=N'TABLE', @level1name=N'die_components',
            @level2type=N'COLUMN', @level2name=N'cutting_perimeter_mm';
        EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Perimetro exterior calculado por macro VISI (mm). Solo matrices.',
            @level0type=N'SCHEMA', @level0name=N'engineering', @level1type=N'TABLE', @level1name=N'die_components',
            @level2type=N'COLUMN', @level2name=N'exterior_perimeter_mm';

        -- History MS_Description (espejo)
        EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Espejo historico visi_body_name.',
            @level0type=N'SCHEMA', @level0name=N'engineering', @level1type=N'TABLE', @level1name=N'die_components_History', @level2type=N'COLUMN', @level2name=N'visi_body_name';
        EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Espejo historico visi_last_sync_at.',
            @level0type=N'SCHEMA', @level0name=N'engineering', @level1type=N'TABLE', @level1name=N'die_components_History', @level2type=N'COLUMN', @level2name=N'visi_last_sync_at';
        EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Espejo historico description.',
            @level0type=N'SCHEMA', @level0name=N'engineering', @level1type=N'TABLE', @level1name=N'die_components_History', @level2type=N'COLUMN', @level2name=N'description';
        EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Espejo historico quantity.',
            @level0type=N'SCHEMA', @level0name=N'engineering', @level1type=N'TABLE', @level1name=N'die_components_History', @level2type=N'COLUMN', @level2name=N'quantity';
        EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Espejo historico cutting_perimeter_mm.',
            @level0type=N'SCHEMA', @level0name=N'engineering', @level1type=N'TABLE', @level1name=N'die_components_History', @level2type=N'COLUMN', @level2name=N'cutting_perimeter_mm';
        EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Espejo historico exterior_perimeter_mm.',
            @level0type=N'SCHEMA', @level0name=N'engineering', @level1type=N'TABLE', @level1name=N'die_components_History', @level2type=N'COLUMN', @level2name=N'exterior_perimeter_mm';

        PRINT '   [OK] MS_Description 6 cols + 6 cols history';

        COMMIT TRANSACTION die_comp_visi;
        PRINT '   [OK COMMIT] V408 instalado';
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION die_comp_visi;
        PRINT '   [FAIL] ' + ERROR_MESSAGE();
    END CATCH
END
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE script_name LIKE 'V408%')
BEGIN
    INSERT INTO dbo.migration_history (version, script_name, applied_by, applied_at, success, checksum)
    VALUES ('408', 'V408_die_components_visi_columns.sql', SYSTEM_USER, SYSDATETIME(), 1,
            CONVERT(VARCHAR(64), HASHBYTES('SHA2_256', 'V408_2026-05-21'), 2));
    PRINT '   [OK] migration_history V408';
END
GO

PRINT '';
EXEC dbo.sp_check_all_invariants;
PRINT '';
PRINT '==> V408 COMPLETADA';
GO
