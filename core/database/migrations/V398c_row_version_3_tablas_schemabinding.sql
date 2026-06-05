/*
================================================================================
  PaverOS - Migracion V398c - row_version para 3 tablas con SCHEMABINDING/RLS
================================================================================
  Numero:      V398c
  Nombre:      row_version_3_tablas_schemabinding
  Fecha:       2026-05-21
  Autores:     Opus (cero parches)
  ADR:         ADR-010 V3

  Bug que resuelve:
    V398b fallo para 3 tablas debido a dependencias SCHEMABOUND:
      - box00_adn.staff           ref master.v_machine_rate_current (VIEW SCHEMABINDING)
      - engineering.dies          ref dbo.sp_rls_engineering_dies (SECURITY POLICY)
      - engineering.product_versions ref dbo.sp_rls_engineering_product_versions (SECURITY POLICY)

  Plan atomico (transaccion unica para minimizar ventana sin RLS):
    1. STAFF:
       - DROP VIEW master.v_machine_rate_current
       - ALTER TABLE box00_adn.staff ADD row_version ROWVERSION
       - CREATE VIEW master.v_machine_rate_current (definicion exacta original)

    2. DIES:
       - ALTER SECURITY POLICY dbo.sp_rls_engineering_dies DROP FILTER PREDICATE ON engineering.dies
       - ALTER TABLE engineering.dies ADD row_version ROWVERSION
       - ALTER SECURITY POLICY dbo.sp_rls_engineering_dies ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON engineering.dies

    3. PRODUCT_VERSIONS:
       - Igual que dies con sp_rls_engineering_product_versions

  Riesgo:
    Durante el DROP FILTER, RLS esta desactivado en la tabla. Mitigado:
    - Todo en una sola transaccion (rollback si algo falla)
    - Ventana < 1 segundo bajo carga normal
    - No hay usuarios externos durante la ejecucion (dev)

  Mini-dictamen Concilio:
    - CISO: ventana sin RLS aceptable en dev. En produccion, hacer en horario
      de menor uso + monitorizar accesos durante la ventana.
    - Arquitecto BD: DROP+ADD FILTER PREDICATE es la forma canonica de
      modificar tablas con security policies. SQL Server soporta esto.
    - QA: smoke obligatorio post — verificar las 3 tablas tienen row_version
      y RLS sigue activo.
================================================================================
*/

SET XACT_ABORT ON;
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

BEGIN TRY
    BEGIN TRANSACTION;

    PRINT '==> V398c inicio';

    -- ════════════════════════════════════════════════════════════════════
    -- 1. STAFF: DROP VIEW + ALTER + CREATE VIEW
    -- ════════════════════════════════════════════════════════════════════
    IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('box00_adn.staff') AND name = 'row_version')
    BEGIN
        PRINT '   [SKIP] box00_adn.staff ya tiene row_version';
    END
    ELSE
    BEGIN
        -- 1a. DROP VIEW (debe existir, lo validamos)
        IF OBJECT_ID('master.v_machine_rate_current','V') IS NOT NULL
        BEGIN
            DROP VIEW master.v_machine_rate_current;
            PRINT '   [OK] DROP VIEW master.v_machine_rate_current';
        END

        -- 1b. ALTER TABLE staff (incluye temporal handling si aplica)
        DECLARE @staff_temporal_type TINYINT;
        SELECT @staff_temporal_type = temporal_type FROM sys.tables WHERE object_id = OBJECT_ID('box00_adn.staff');

        IF @staff_temporal_type = 2
        BEGIN
            DECLARE @staff_history_schema SYSNAME, @staff_history_table SYSNAME;
            SELECT
                @staff_history_schema = OBJECT_SCHEMA_NAME(history_table_id),
                @staff_history_table  = OBJECT_NAME(history_table_id)
            FROM sys.tables WHERE object_id = OBJECT_ID('box00_adn.staff');

            DECLARE @sql_off NVARCHAR(MAX) = N'ALTER TABLE box00_adn.staff SET (SYSTEM_VERSIONING = OFF);';
            EXEC sp_executesql @sql_off;

            ALTER TABLE box00_adn.staff ADD row_version ROWVERSION NOT NULL;

            DECLARE @sql_history_add NVARCHAR(MAX) = N'ALTER TABLE ' + QUOTENAME(@staff_history_schema) + N'.' + QUOTENAME(@staff_history_table) + N' ADD row_version BINARY(8) NULL;';
            EXEC sp_executesql @sql_history_add;

            DECLARE @sql_on NVARCHAR(MAX) = N'ALTER TABLE box00_adn.staff SET (SYSTEM_VERSIONING = ON (HISTORY_TABLE = ' + QUOTENAME(@staff_history_schema) + N'.' + QUOTENAME(@staff_history_table) + N'));';
            EXEC sp_executesql @sql_on;

            PRINT '   [OK] ALTER staff + history table (temporal)';
        END
        ELSE
        BEGIN
            ALTER TABLE box00_adn.staff ADD row_version ROWVERSION NOT NULL;
            PRINT '   [OK] ALTER staff add row_version';
        END

        -- 1c. CREATE VIEW (definicion EXACTA original)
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

        -- Documentar row_version
        EXEC sys.sp_addextendedproperty
            @name = N'MS_Description',
            @value = N'Optimistic locking token (rowversion). V398c (ADR-010 V3).',
            @level0type = N'SCHEMA', @level0name = N'box00_adn',
            @level1type = N'TABLE',  @level1name = N'staff',
            @level2type = N'COLUMN', @level2name = N'row_version';
    END

    -- ════════════════════════════════════════════════════════════════════
    -- 2. DIES: ALTER SECURITY POLICY DROP/ADD FILTER PREDICATE
    -- ════════════════════════════════════════════════════════════════════
    IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('engineering.dies') AND name = 'row_version')
    BEGIN
        PRINT '   [SKIP] engineering.dies ya tiene row_version';
    END
    ELSE
    BEGIN
        ALTER SECURITY POLICY dbo.sp_rls_engineering_dies
            DROP FILTER PREDICATE ON engineering.dies;
        PRINT '   [OK] DROP FILTER PREDICATE dies (ventana sin RLS abierta)';

        ALTER TABLE engineering.dies ADD row_version ROWVERSION NOT NULL;
        PRINT '   [OK] ALTER engineering.dies add row_version';

        ALTER SECURITY POLICY dbo.sp_rls_engineering_dies
            ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON engineering.dies;
        PRINT '   [OK] ADD FILTER PREDICATE dies (RLS cerrada)';

        EXEC sys.sp_addextendedproperty
            @name = N'MS_Description',
            @value = N'Optimistic locking token (rowversion). V398c (ADR-010 V3).',
            @level0type = N'SCHEMA', @level0name = N'engineering',
            @level1type = N'TABLE',  @level1name = N'dies',
            @level2type = N'COLUMN', @level2name = N'row_version';
    END

    -- ════════════════════════════════════════════════════════════════════
    -- 3. PRODUCT_VERSIONS: ALTER SECURITY POLICY DROP/ADD FILTER PREDICATE
    -- ════════════════════════════════════════════════════════════════════
    IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('engineering.product_versions') AND name = 'row_version')
    BEGIN
        PRINT '   [SKIP] engineering.product_versions ya tiene row_version';
    END
    ELSE
    BEGIN
        ALTER SECURITY POLICY dbo.sp_rls_engineering_product_versions
            DROP FILTER PREDICATE ON engineering.product_versions;
        PRINT '   [OK] DROP FILTER PREDICATE product_versions';

        ALTER TABLE engineering.product_versions ADD row_version ROWVERSION NOT NULL;
        PRINT '   [OK] ALTER engineering.product_versions add row_version';

        ALTER SECURITY POLICY dbo.sp_rls_engineering_product_versions
            ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON engineering.product_versions;
        PRINT '   [OK] ADD FILTER PREDICATE product_versions';

        EXEC sys.sp_addextendedproperty
            @name = N'MS_Description',
            @value = N'Optimistic locking token (rowversion). V398c (ADR-010 V3).',
            @level0type = N'SCHEMA', @level0name = N'engineering',
            @level1type = N'TABLE',  @level1name = N'product_versions',
            @level2type = N'COLUMN', @level2name = N'row_version';
    END

    -- Verificacion final
    DECLARE @missing INT;
    SELECT @missing = COUNT(*)
    FROM (VALUES
        ('box00_adn.staff'),
        ('engineering.dies'),
        ('engineering.product_versions')
    ) t(tbl)
    WHERE NOT EXISTS (
        SELECT 1 FROM sys.columns c
        WHERE c.object_id = OBJECT_ID(t.tbl) AND c.name = 'row_version'
    );

    IF @missing > 0
    BEGIN
        RAISERROR('V398c: faltan %d tablas con row_version. Rollback.', 16, 1, @missing);
        RETURN;
    END

    -- Verificar RLS sigue activo en dies/product_versions
    DECLARE @rls_active INT;
    SELECT @rls_active = COUNT(*)
    FROM sys.security_policies sp
    JOIN sys.security_predicates p ON p.object_id = sp.object_id
    WHERE sp.is_enabled = 1
      AND OBJECT_SCHEMA_NAME(p.target_object_id) + '.' + OBJECT_NAME(p.target_object_id)
          IN ('engineering.dies','engineering.product_versions');

    IF @rls_active < 2
    BEGIN
        RAISERROR('V398c: solo %d de 2 RLS policies activas. Rollback.', 16, 1, @rls_active);
        RETURN;
    END

    PRINT '   [OK] Verificacion final: 3 tablas con row_version, 2 RLS policies activas';

    -- Registrar V398c
    IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE script_name LIKE 'V398c%')
    BEGIN
        INSERT INTO dbo.migration_history
            (version, script_name, applied_by, applied_at, success, checksum)
        VALUES
            ('398.3',
             'V398c_row_version_3_tablas_schemabinding.sql',
             SYSTEM_USER,
             SYSDATETIME(),
             1,
             CONVERT(VARCHAR(64), HASHBYTES('SHA2_256', 'V398c_2026-05-21'), 2));
        PRINT '   [OK] Registrada en migration_history';
    END

    COMMIT TRANSACTION;
    PRINT '';
    PRINT '==> V398c COMPLETADA';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '';
    PRINT '==> V398c FALLIDA. Error: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO

PRINT '';
PRINT '==> Smoke invariantes:';
EXEC dbo.sp_check_all_invariants;
GO
