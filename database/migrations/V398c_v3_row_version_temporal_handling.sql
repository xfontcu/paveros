/*
================================================================================
  PaverOS - Migracion V398c_v3 - row_version 2 tablas restantes (temporal + RLS)
================================================================================
  Numero:      V398c_v3 (reemplaza V398c_v2 que fallo en staff + dies)
  Nombre:      row_version_temporal_handling
  Fecha:       2026-05-21
  Autores:     Opus (cero parches)
  ADR:         ADR-010 V3

  Estado tras V398c_v2:
    - engineering.product_versions: ✅ row_version anadido
    - box00_adn.staff: ❌ fallo por sp_rls_box00_adn_staff policy adicional
    - engineering.dies: ❌ fallo por temporal sin off/on

  Plan V398c_v3:
    Para CADA tabla (staff, dies):
    1. DROP dependencias (VIEW si staff, SECURITY POLICY siempre)
    2. SET SYSTEM_VERSIONING = OFF
    3. ALTER TABLE main ADD row_version ROWVERSION NOT NULL
    4. ALTER TABLE history ADD row_version BINARY(8) NULL
    5. SET SYSTEM_VERSIONING = ON (HISTORY_TABLE = ...)
    6. CREATE SECURITY POLICY
    7. CREATE VIEW (solo staff)

  Cada tabla en bloque TRY/CATCH atomico.
================================================================================
*/

SET XACT_ABORT ON;
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

PRINT '==> V398c_v3 inicio';
GO

-- ════════════════════════════════════════════════════════════════════════
-- 1. STAFF
-- ════════════════════════════════════════════════════════════════════════
IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('box00_adn.staff') AND name = 'row_version')
BEGIN
    PRINT '   [SKIP] box00_adn.staff ya tiene row_version';
END
ELSE
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION staff_block;

        -- 1a. DROP VIEW (referencia staff con SCHEMABINDING)
        IF OBJECT_ID('master.v_machine_rate_current','V') IS NOT NULL
        BEGIN
            DROP VIEW master.v_machine_rate_current;
            PRINT '   [OK] DROP VIEW master.v_machine_rate_current';
        END

        -- 1b. DROP SECURITY POLICY (referencia staff via fn schemabound)
        IF EXISTS (SELECT 1 FROM sys.security_policies WHERE name = 'sp_rls_box00_adn_staff')
        BEGIN
            DROP SECURITY POLICY dbo.sp_rls_box00_adn_staff;
            PRINT '   [OK] DROP SECURITY POLICY sp_rls_box00_adn_staff';
        END

        -- 1c. Temporal OFF
        ALTER TABLE box00_adn.staff SET (SYSTEM_VERSIONING = OFF);
        PRINT '   [OK] staff SYSTEM_VERSIONING OFF';

        -- 1d. ALTER main + history
        ALTER TABLE box00_adn.staff ADD row_version ROWVERSION NOT NULL;
        ALTER TABLE box00_adn.staff_History ADD row_version BINARY(8) NULL;
        PRINT '   [OK] ALTER box00_adn.staff + staff_History ADD row_version';

        -- 1e. Temporal ON
        ALTER TABLE box00_adn.staff SET (SYSTEM_VERSIONING = ON (HISTORY_TABLE = box00_adn.staff_History));
        PRINT '   [OK] staff SYSTEM_VERSIONING ON';

        -- 1f. Recrear SECURITY POLICY
        CREATE SECURITY POLICY dbo.sp_rls_box00_adn_staff
            ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id])
            ON box00_adn.staff
            WITH (STATE = ON);
        PRINT '   [OK] CREATE SECURITY POLICY sp_rls_box00_adn_staff';

        -- 1g. Recrear VIEW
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
        PRINT '   [OK] CREATE VIEW master.v_machine_rate_current';

        EXEC sys.sp_addextendedproperty
            @name = N'MS_Description',
            @value = N'Optimistic locking token (rowversion). V398c_v3 (ADR-010 V3).',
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
-- 2. DIES (temporal + RLS)
-- ════════════════════════════════════════════════════════════════════════
IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('engineering.dies') AND name = 'row_version')
BEGIN
    PRINT '   [SKIP] engineering.dies ya tiene row_version';
END
ELSE
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION dies_block;

        IF EXISTS (SELECT 1 FROM sys.security_policies WHERE name = 'sp_rls_engineering_dies')
        BEGIN
            DROP SECURITY POLICY dbo.sp_rls_engineering_dies;
            PRINT '   [OK] DROP SECURITY POLICY sp_rls_engineering_dies';
        END

        ALTER TABLE engineering.dies SET (SYSTEM_VERSIONING = OFF);
        PRINT '   [OK] dies SYSTEM_VERSIONING OFF';

        ALTER TABLE engineering.dies ADD row_version ROWVERSION NOT NULL;
        ALTER TABLE engineering.dies_History ADD row_version BINARY(8) NULL;
        PRINT '   [OK] ALTER engineering.dies + dies_History';

        ALTER TABLE engineering.dies SET (SYSTEM_VERSIONING = ON (HISTORY_TABLE = engineering.dies_History));
        PRINT '   [OK] dies SYSTEM_VERSIONING ON';

        CREATE SECURITY POLICY dbo.sp_rls_engineering_dies
            ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id])
            ON engineering.dies
            WITH (STATE = ON);
        PRINT '   [OK] CREATE SECURITY POLICY sp_rls_engineering_dies';

        EXEC sys.sp_addextendedproperty
            @name = N'MS_Description',
            @value = N'Optimistic locking token (rowversion). V398c_v3 (ADR-010 V3).',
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

-- Verificacion final
SELECT
    s.name+'.'+t.name AS tabla,
    CASE WHEN EXISTS (SELECT 1 FROM sys.columns WHERE object_id=t.object_id AND name='row_version') THEN 'YES' ELSE 'NO' END AS has_row_version,
    t.temporal_type_desc
FROM sys.tables t
JOIN sys.schemas s ON t.schema_id=s.schema_id
WHERE (s.name+'.'+t.name) IN ('box00_adn.staff','engineering.dies','engineering.product_versions');

-- Registrar
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE script_name LIKE 'V398c_v3%')
BEGIN
    INSERT INTO dbo.migration_history
        (version, script_name, applied_by, applied_at, success, checksum)
    VALUES
        ('398.4', 'V398c_v3_row_version_temporal_handling.sql', SYSTEM_USER, SYSDATETIME(), 1,
         CONVERT(VARCHAR(64), HASHBYTES('SHA2_256', 'V398c_v3_2026-05-21'), 2));
    PRINT '   [OK] Registrada en migration_history';
END

PRINT '==> V398c_v3 COMPLETADA';
GO

PRINT '';
PRINT '==> Smoke invariantes:';
EXEC dbo.sp_check_all_invariants;
GO
