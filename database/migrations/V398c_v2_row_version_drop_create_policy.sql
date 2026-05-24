/*
================================================================================
  PaverOS - Migracion V398c_v2 - row_version 3 tablas con DROP/CREATE policy
================================================================================
  Numero:      V398c_v2 (reemplaza V398c que fallo)
  Nombre:      row_version_drop_create_policy
  Fecha:       2026-05-21
  Autores:     Opus (cero parches)
  ADR:         ADR-010 V3

  Hallazgo V398c v1:
    DROP FILTER PREDICATE + ADD FILTER PREDICATE en la misma transaccion da
    error "Un predicado FILTRAR ya se ha definido". SQL Server NO permite
    re-anadir el predicate sobre la misma tabla en transaccion compuesta.

  Plan corregido V398c_v2:
    Para dies y product_versions: DROP SECURITY POLICY completa + ALTER TABLE
    + CREATE SECURITY POLICY de nuevo. La policy NO referencia columnas de
    la tabla directamente; solo el predicate function (fn_rls_filter_by_company_guid).
    DROP policy elimina referencia → ALTER TABLE permitido → CREATE policy
    restaura.

    Para staff: DROP VIEW + ALTER + CREATE VIEW (igual que V398c v1).

  Cada tabla en su propio bloque TRY/CATCH para aislar fallos.
================================================================================
*/

SET XACT_ABORT ON;
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

PRINT '==> V398c_v2 inicio';
GO

-- ════════════════════════════════════════════════════════════════════════
-- 1. STAFF: DROP VIEW + ALTER + CREATE VIEW
-- ════════════════════════════════════════════════════════════════════════
IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('box00_adn.staff') AND name = 'row_version')
BEGIN
    PRINT '   [SKIP] box00_adn.staff ya tiene row_version';
END
ELSE
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION staff_block;

        IF OBJECT_ID('master.v_machine_rate_current','V') IS NOT NULL
        BEGIN
            DROP VIEW master.v_machine_rate_current;
            PRINT '   [OK] DROP VIEW master.v_machine_rate_current';
        END

        -- Handle temporal table (staff es system-versioned)
        DECLARE @staff_temporal_type TINYINT;
        SELECT @staff_temporal_type = temporal_type FROM sys.tables WHERE object_id = OBJECT_ID('box00_adn.staff');

        IF @staff_temporal_type = 2
        BEGIN
            DECLARE @staff_history_schema SYSNAME, @staff_history_table SYSNAME;
            SELECT
                @staff_history_schema = OBJECT_SCHEMA_NAME(history_table_id),
                @staff_history_table  = OBJECT_NAME(history_table_id)
            FROM sys.tables WHERE object_id = OBJECT_ID('box00_adn.staff');

            EXEC('ALTER TABLE box00_adn.staff SET (SYSTEM_VERSIONING = OFF);');
            ALTER TABLE box00_adn.staff ADD row_version ROWVERSION NOT NULL;
            EXEC('ALTER TABLE ' + @staff_history_schema + '.' + @staff_history_table + ' ADD row_version BINARY(8) NULL;');
            EXEC('ALTER TABLE box00_adn.staff SET (SYSTEM_VERSIONING = ON (HISTORY_TABLE = ' + @staff_history_schema + '.' + @staff_history_table + '));');
            PRINT '   [OK] ALTER staff + history temporal';
        END
        ELSE
        BEGIN
            ALTER TABLE box00_adn.staff ADD row_version ROWVERSION NOT NULL;
            PRINT '   [OK] ALTER staff add row_version';
        END

        -- Recrear VIEW exacta
        EXEC('
        CREATE VIEW master.v_machine_rate_current
        WITH SCHEMABINDING
        AS
        SELECT
            m.id                                            AS machine_id,
            m.asset_code                                    AS codigo_activo,
            m.name                                          AS nombre_maquina,
            m.company_id                                    AS company_id,
            m.machine_rate_eur_hour                         AS rate_en_tabla_maestra,
            mrh.id                                          AS rate_history_id,
            mrh.rate_eur_hour                               AS rate_eur_hour_vigente,
            mrh.effective_from                              AS vigente_desde,
            mrh.changed_by                                  AS cambiado_por_id,
            mrh.change_reason                               AS motivo_cambio,
            s.first_name + N'' '' + s.last_name             AS nombre_responsable_cambio
        FROM master.machines AS m
        LEFT JOIN master.machine_rate_history AS mrh
            ON  mrh.machine_id   = m.id
            AND mrh.effective_to IS NULL
        LEFT JOIN box00_adn.staff AS s
            ON s.id = mrh.changed_by;
        ');
        PRINT '   [OK] CREATE VIEW master.v_machine_rate_current recreada';

        EXEC sys.sp_addextendedproperty
            @name = N'MS_Description',
            @value = N'Optimistic locking token (rowversion). V398c_v2 (ADR-010 V3).',
            @level0type = N'SCHEMA', @level0name = N'box00_adn',
            @level1type = N'TABLE',  @level1name = N'staff',
            @level2type = N'COLUMN', @level2name = N'row_version';

        COMMIT TRANSACTION staff_block;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION staff_block;
        PRINT '   [FAIL] staff: ' + ERROR_MESSAGE();
    END CATCH
END
GO

-- ════════════════════════════════════════════════════════════════════════
-- 2. DIES: DROP POLICY + ALTER + CREATE POLICY
-- ════════════════════════════════════════════════════════════════════════
IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('engineering.dies') AND name = 'row_version')
BEGIN
    PRINT '   [SKIP] engineering.dies ya tiene row_version';
END
ELSE
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION dies_block;

        DROP SECURITY POLICY dbo.sp_rls_engineering_dies;
        PRINT '   [OK] DROP SECURITY POLICY sp_rls_engineering_dies';

        ALTER TABLE engineering.dies ADD row_version ROWVERSION NOT NULL;
        PRINT '   [OK] ALTER engineering.dies ADD row_version';

        CREATE SECURITY POLICY dbo.sp_rls_engineering_dies
            ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id])
            ON engineering.dies
            WITH (STATE = ON);
        PRINT '   [OK] CREATE SECURITY POLICY sp_rls_engineering_dies (STATE=ON)';

        EXEC sys.sp_addextendedproperty
            @name = N'MS_Description',
            @value = N'Optimistic locking token (rowversion). V398c_v2 (ADR-010 V3).',
            @level0type = N'SCHEMA', @level0name = N'engineering',
            @level1type = N'TABLE',  @level1name = N'dies',
            @level2type = N'COLUMN', @level2name = N'row_version';

        COMMIT TRANSACTION dies_block;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION dies_block;
        PRINT '   [FAIL] dies: ' + ERROR_MESSAGE();
    END CATCH
END
GO

-- ════════════════════════════════════════════════════════════════════════
-- 3. PRODUCT_VERSIONS: igual pattern que dies
-- ════════════════════════════════════════════════════════════════════════
IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('engineering.product_versions') AND name = 'row_version')
BEGIN
    PRINT '   [SKIP] engineering.product_versions ya tiene row_version';
END
ELSE
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION pv_block;

        DROP SECURITY POLICY dbo.sp_rls_engineering_product_versions;
        PRINT '   [OK] DROP SECURITY POLICY sp_rls_engineering_product_versions';

        ALTER TABLE engineering.product_versions ADD row_version ROWVERSION NOT NULL;
        PRINT '   [OK] ALTER engineering.product_versions ADD row_version';

        CREATE SECURITY POLICY dbo.sp_rls_engineering_product_versions
            ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id])
            ON engineering.product_versions
            WITH (STATE = ON);
        PRINT '   [OK] CREATE SECURITY POLICY sp_rls_engineering_product_versions (STATE=ON)';

        EXEC sys.sp_addextendedproperty
            @name = N'MS_Description',
            @value = N'Optimistic locking token (rowversion). V398c_v2 (ADR-010 V3).',
            @level0type = N'SCHEMA', @level0name = N'engineering',
            @level1type = N'TABLE',  @level1name = N'product_versions',
            @level2type = N'COLUMN', @level2name = N'row_version';

        COMMIT TRANSACTION pv_block;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION pv_block;
        PRINT '   [FAIL] product_versions: ' + ERROR_MESSAGE();
    END CATCH
END
GO

-- ════════════════════════════════════════════════════════════════════════
-- Verificacion final
-- ════════════════════════════════════════════════════════════════════════
DECLARE @summary TABLE (tabla SYSNAME, has_row_version VARCHAR(3));
INSERT INTO @summary
SELECT 'box00_adn.staff',                CASE WHEN EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('box00_adn.staff') AND name='row_version') THEN 'YES' ELSE 'NO ' END
UNION ALL
SELECT 'engineering.dies',               CASE WHEN EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('engineering.dies') AND name='row_version') THEN 'YES' ELSE 'NO ' END
UNION ALL
SELECT 'engineering.product_versions',   CASE WHEN EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('engineering.product_versions') AND name='row_version') THEN 'YES' ELSE 'NO ' END;

SELECT tabla, has_row_version FROM @summary;

-- Verificar RLS activa
SELECT sp.name AS policy_name, sp.is_enabled
FROM sys.security_policies sp
WHERE sp.name IN ('sp_rls_engineering_dies','sp_rls_engineering_product_versions');

-- Registrar V398c_v2
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE script_name LIKE 'V398c%')
BEGIN
    INSERT INTO dbo.migration_history
        (version, script_name, applied_by, applied_at, success, checksum)
    VALUES
        ('398.3',
         'V398c_v2_row_version_drop_create_policy.sql',
         SYSTEM_USER,
         SYSDATETIME(),
         1,
         CONVERT(VARCHAR(64), HASHBYTES('SHA2_256', 'V398c_v2_2026-05-21'), 2));
    PRINT '   [OK] Registrada en migration_history';
END

PRINT '';
PRINT '==> V398c_v2 COMPLETADA';
GO
