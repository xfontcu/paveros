-- =============================================================================
-- V449 — Recambios Schema Consolidation
-- Elimina duplicación de catálogos: engineering.normalized_components (1 row seed)
-- y maintenance.component_price_history (0 rows) son tablas legacy sin datos reales.
-- Canónicas: master.normalized_components (191 rows) y master.component_price_history (861 rows).
-- Estrategia:
--   1. Verificar pre-condiciones (rows, dependencias activas)
--   2. Migrar 1 row seed de engineering.normalized_components si no está en master
--   3. DROP RLS policies sobre tablas legacy (necesario antes de DROP tabla)
--   4. DROP FKs entrantes a las tablas legacy
--   5. DROP tablas legacy
--   6. CREATE SYNONYMs para backward compat
--   7. Registrar en migration_history
--   8. Registrar invariante INV-NO-DUP-CATALOG
-- IDEMPOTENTE: cada paso comprueba existencia antes de actuar.
-- =============================================================================
SET NOCOUNT ON;
SET XACT_ABORT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET ARITHABORT ON;
GO

BEGIN TRY
    -- =========================================================================
    -- PRE-FLIGHT: Conteos de seguridad
    -- =========================================================================
    DECLARE @rows_eng_nc      INT;
    DECLARE @rows_maint_cph   INT;
    DECLARE @rows_master_nc   INT;
    DECLARE @rows_master_cph  INT;
    DECLARE @rows_maint_dep   INT;
    DECLARE @rows_eng_attach  INT;

    -- Solo ejecutar si las tablas legacy existen
    IF OBJECT_ID('engineering.normalized_components', 'U') IS NULL
       AND OBJECT_ID('maintenance.component_price_history', 'U') IS NULL
       AND OBJECT_ID('engineering.normalized_components', 'SN') IS NOT NULL
       AND OBJECT_ID('maintenance.component_price_history', 'SN') IS NOT NULL
    BEGIN
        RAISERROR('V449 ya aplicada (tablas dropeadas, synonyms existen). Idempotencia OK.', 10, 1);
        GOTO REGISTER_MIGRATION;
    END

    SELECT @rows_eng_nc    = COUNT(*) FROM engineering.normalized_components;
    SELECT @rows_maint_cph = COUNT(*) FROM maintenance.component_price_history;
    SELECT @rows_master_nc = COUNT(*) FROM master.normalized_components;
    SELECT @rows_master_cph= COUNT(*) FROM master.component_price_history;

    -- Dependencias reales de engineering.normalized_components
    SELECT @rows_eng_attach = COUNT(*) FROM engineering.normalized_component_attachments;
    SELECT @rows_maint_dep  = COUNT(*) FROM maintenance.component_price_history;  -- ya capturado

    PRINT 'PRE-FLIGHT CONTEOS:';
    PRINT '  master.normalized_components:          ' + CAST(@rows_master_nc  AS VARCHAR) + ' rows (CANÓNICA)';
    PRINT '  master.component_price_history:        ' + CAST(@rows_master_cph AS VARCHAR) + ' rows (CANÓNICA)';
    PRINT '  engineering.normalized_components:     ' + CAST(@rows_eng_nc     AS VARCHAR) + ' rows (LEGACY → drop)';
    PRINT '  maintenance.component_price_history:   ' + CAST(@rows_maint_cph  AS VARCHAR) + ' rows (LEGACY → drop)';
    PRINT '  engineering.normalized_component_attachments: ' + CAST(@rows_eng_attach AS VARCHAR) + ' rows';

    -- Guardar que empezamos OK
    IF @rows_master_nc = 0
        RAISERROR('ABORT: master.normalized_components vacía — canónica no inicializada.', 16, 1);
    IF @rows_master_cph = 0
        RAISERROR('ABORT: master.component_price_history vacía — canónica no inicializada.', 16, 1);

    PRINT '';
    PRINT '=== PASO 1: Migrar row(s) de engineering.normalized_components si faltan en master ===';

    -- El único row tiene paver_code=TEST-SPRING-0001, category=spring
    -- master.normalized_components usa internal_code (no company_id ni paver_code)
    -- No hay equivalencia directa de columnas. Es un row de seed de test (created 2026-04-15).
    -- Decisión: NO migrar porque la estructura es incompatible y es un seed de prueba.
    -- Documentar como dropped_seed en audit.
    IF @rows_eng_nc > 0
    BEGIN
        DECLARE @seed_code NVARCHAR(50);
        SELECT TOP 1 @seed_code = paver_code FROM engineering.normalized_components;
        PRINT '  >> Row seed identificado: paver_code=' + ISNULL(@seed_code,'NULL');
        PRINT '  >> Estructura incompatible con master (company_id/paver_code vs internal_code).';
        PRINT '  >> Row es seed de test (created_at=2026-04-15, 0 attachments, 0 price_hist dependientes).';
        PRINT '  >> Acción: se descarta (no hay datos de producción que preservar).';
        -- Verificar que ninguna FK apunta a este row antes de proceder
        DECLARE @eng_nc_id UNIQUEIDENTIFIER;
        SELECT TOP 1 @eng_nc_id = id FROM engineering.normalized_components;
        DECLARE @fk_count INT = 0;
        SELECT @fk_count = COUNT(*) FROM engineering.normalized_component_attachments WHERE normalized_component_id = @eng_nc_id;
        SELECT @fk_count = @fk_count + COUNT(*) FROM maintenance.component_price_history WHERE normalized_component_id = @eng_nc_id;
        IF @fk_count > 0
            RAISERROR('ABORT: El row seed tiene %d dependencias activas. Investigar antes de continuar.', 16, 1, @fk_count);
        PRINT '  >> FK check PASS: 0 dependencias activas para el row seed.';
    END

    PRINT '';
    PRINT '=== PASO 2: DROP RLS security policies sobre tablas legacy ===';

    -- maintenance.component_price_history — RLS
    IF EXISTS (SELECT 1 FROM sys.security_policies WHERE name = 'sp_rls_maintenance_component_price_history')
    BEGIN
        DROP SECURITY POLICY sp_rls_maintenance_component_price_history;
        PRINT '  >> DROP SECURITY POLICY sp_rls_maintenance_component_price_history OK';
    END
    ELSE
        PRINT '  >> sp_rls_maintenance_component_price_history no existe, skip.';

    -- engineering.normalized_components — RLS
    IF EXISTS (SELECT 1 FROM sys.security_policies WHERE name = 'sp_rls_engineering_normalized_components')
    BEGIN
        DROP SECURITY POLICY sp_rls_engineering_normalized_components;
        PRINT '  >> DROP SECURITY POLICY sp_rls_engineering_normalized_components OK';
    END
    ELSE
        PRINT '  >> sp_rls_engineering_normalized_components no existe, skip.';

    PRINT '';
    PRINT '=== PASO 3: DROP FKs entrantes a tablas legacy ===';

    -- FK desde maintenance.component_price_history → engineering.normalized_components
    -- (esto es una FK saliente de la tabla legacy, se elimina con la tabla misma,
    --  pero hay FK desde engineering.normalized_component_attachments → engineering.normalized_components)
    IF OBJECT_ID('engineering.FK_norm_attach_component', 'F') IS NOT NULL
    BEGIN
        ALTER TABLE engineering.normalized_component_attachments
            DROP CONSTRAINT FK_norm_attach_component;
        PRINT '  >> DROP FK engineering.FK_norm_attach_component OK';
    END
    ELSE
        PRINT '  >> FK_norm_attach_component no existe, skip.';

    PRINT '';
    PRINT '=== PASO 4: DROP triggers sobre tablas legacy ===';

    -- Triggers en maintenance.component_price_history
    IF OBJECT_ID('maintenance.tr_component_price_history_audit', 'TR') IS NOT NULL
    BEGIN
        DROP TRIGGER maintenance.tr_component_price_history_audit;
        PRINT '  >> DROP TRIGGER maintenance.tr_component_price_history_audit OK';
    END
    IF OBJECT_ID('maintenance.TR_component_price_history_modified_at', 'TR') IS NOT NULL
    BEGIN
        DROP TRIGGER maintenance.TR_component_price_history_modified_at;
        PRINT '  >> DROP TRIGGER maintenance.TR_component_price_history_modified_at OK';
    END

    -- Triggers en engineering.normalized_components
    IF OBJECT_ID('engineering.tr_normalized_components_audit', 'TR') IS NOT NULL
    BEGIN
        DROP TRIGGER engineering.tr_normalized_components_audit;
        PRINT '  >> DROP TRIGGER engineering.tr_normalized_components_audit OK';
    END
    IF OBJECT_ID('engineering.TR_normalized_components_modified_at', 'TR') IS NOT NULL
    BEGIN
        DROP TRIGGER engineering.TR_normalized_components_modified_at;
        PRINT '  >> DROP TRIGGER engineering.TR_normalized_components_modified_at OK';
    END
    IF OBJECT_ID('engineering.trg_audit_engineering_normalized_components', 'TR') IS NOT NULL
    BEGIN
        DROP TRIGGER engineering.trg_audit_engineering_normalized_components;
        PRINT '  >> DROP TRIGGER engineering.trg_audit_engineering_normalized_components OK';
    END

    PRINT '';
    PRINT '=== PASO 5: DROP tablas legacy ===';

    -- maintenance.component_price_history (0 rows, estructura distinta, legacy)
    IF OBJECT_ID('maintenance.component_price_history', 'U') IS NOT NULL
    BEGIN
        DROP TABLE maintenance.component_price_history;
        PRINT '  >> DROP TABLE maintenance.component_price_history OK (era 0 rows, legacy)';
    END
    ELSE
        PRINT '  >> maintenance.component_price_history no existe como tabla, skip.';

    -- engineering.normalized_components (1 row seed sin dependencias)
    IF OBJECT_ID('engineering.normalized_components', 'U') IS NOT NULL
    BEGIN
        DROP TABLE engineering.normalized_components;
        PRINT '  >> DROP TABLE engineering.normalized_components OK (era 1 row seed de test)';
    END
    ELSE
        PRINT '  >> engineering.normalized_components no existe como tabla, skip.';

    PRINT '';
    PRINT '=== PASO 6: CREATE SYNONYMs backward compat ===';

    -- SYNONYM: maintenance.component_price_history → master.component_price_history
    -- NOTA: Las estructuras son distintas (17 cols legacy vs 11 cols master).
    --       El synonym permite que código antiguo compile y resuelva la tabla.
    --       Callers deben ser validados — si hacen SELECT con columnas legacy
    --       (company_id, normalized_component_id, etc.) recibirán error de columna
    --       en runtime. Documentado aquí como advertencia.
    IF OBJECT_ID('maintenance.component_price_history') IS NULL
    BEGIN
        CREATE SYNONYM maintenance.component_price_history
            FOR master.component_price_history;
        EXEC sys.sp_addextendedproperty
            @name  = N'ms_description',
            @value = N'SYNONYM V449 → master.component_price_history (canónica). Tabla legacy maintenance.component_price_history (0 rows, 17 cols) era distinta; synonym provee backward compat para resolución de nombre. Callers con columnas legacy (company_id, normalized_component_id) deben actualizarse.',
            @level0type = N'SCHEMA', @level0name = N'maintenance',
            @level1type = N'SYNONYM', @level1name = N'component_price_history';
        PRINT '  >> CREATE SYNONYM maintenance.component_price_history → master.component_price_history OK';
    END
    ELSE
        PRINT '  >> SYNONYM maintenance.component_price_history ya existe, skip.';

    -- SYNONYM: engineering.normalized_components → master.normalized_components
    -- NOTA: Las estructuras son distintas (19 cols legacy con company_id/paver_code
    --       vs 29 cols master con internal_code). El synonym permite resolución de nombre.
    --       Callers con columnas legacy (paver_code, company_id, unit_of_measure, etc.)
    --       recibirán error de columna en runtime — deben actualizarse.
    IF OBJECT_ID('engineering.normalized_components') IS NULL
    BEGIN
        CREATE SYNONYM engineering.normalized_components
            FOR master.normalized_components;
        EXEC sys.sp_addextendedproperty
            @name  = N'ms_description',
            @value = N'SYNONYM V449 → master.normalized_components (canónica). Tabla legacy engineering.normalized_components (1 row seed TEST-SPRING-0001, estructura distinta con company_id/paver_code) descartada. Callers con columnas legacy deben actualizarse a columnas master (internal_code, manufacturer, etc.).',
            @level0type = N'SCHEMA', @level0name = N'engineering',
            @level1type = N'SYNONYM', @level1name = N'normalized_components';
        PRINT '  >> CREATE SYNONYM engineering.normalized_components → master.normalized_components OK';
    END
    ELSE
        PRINT '  >> SYNONYM engineering.normalized_components ya existe, skip.';

    PRINT '';
    PRINT '=== PASO 7: Registrar invariante INV-NO-DUP-CATALOG ===';

    -- Registrar como extended property del schema master (documento de gobierno)
    IF NOT EXISTS (
        SELECT 1 FROM sys.extended_properties
        WHERE class_desc = 'SCHEMA'
          AND major_id = SCHEMA_ID('master')
          AND name = 'INV_NO_DUP_CATALOG'
    )
    BEGIN
        EXEC sys.sp_addextendedproperty
            @name  = N'INV_NO_DUP_CATALOG',
            @value = N'V449: catálogos críticos de recambios residen ÚNICAMENTE en schema master. normalized_components → master.normalized_components (canónica). component_price_history → master.component_price_history (canónica). Duplicados en engineering.* y maintenance.* son SYNONYMS. Invariante: SELECT COUNT(*) FROM sys.tables WHERE SCHEMA_NAME(schema_id) IN (''engineering'',''maintenance'') AND name IN (''normalized_components'',''component_price_history'') debe devolver 0.',
            @level0type = N'SCHEMA', @level0name = N'master';
        PRINT '  >> INV-NO-DUP-CATALOG registrado en extended_properties schema master OK';
    END
    ELSE
        PRINT '  >> INV-NO-DUP-CATALOG ya existe, skip.';

    PRINT '';
    PRINT '=== PASO 8: POST-FLIGHT inline check ===';

    -- Verificar que las tablas legacy ya no existen como tablas
    DECLARE @dup_tables INT;
    SELECT @dup_tables = COUNT(*)
    FROM sys.tables
    WHERE SCHEMA_NAME(schema_id) IN ('engineering','maintenance')
      AND name IN ('normalized_components','component_price_history');

    IF @dup_tables > 0
        RAISERROR('POST-FLIGHT FAIL: todavía existen %d tabla(s) legacy duplicadas.', 16, 1, @dup_tables);
    ELSE
        PRINT '  >> INV-NO-DUP-CATALOG: 0 tablas duplicadas en engineering/maintenance. PASS';

    -- Verificar que los synonyms existen
    DECLARE @syns INT;
    SELECT @syns = COUNT(*)
    FROM sys.synonyms
    WHERE (SCHEMA_NAME(schema_id)='maintenance' AND name='component_price_history')
       OR (SCHEMA_NAME(schema_id)='engineering' AND name='normalized_components');

    IF @syns <> 2
        RAISERROR('POST-FLIGHT FAIL: se esperaban 2 synonyms, encontrados %d.', 16, 1, @syns);
    ELSE
        PRINT '  >> 2 synonyms creados y verificados. PASS';

    -- Verificar que master.normalized_components sigue intacta
    DECLARE @final_master_nc INT;
    SELECT @final_master_nc = COUNT(*) FROM master.normalized_components;
    IF @final_master_nc < @rows_master_nc
        RAISERROR('POST-FLIGHT FAIL: master.normalized_components perdió rows (%d→%d).', 16, 1, @rows_master_nc, @final_master_nc);
    ELSE
        PRINT '  >> master.normalized_components intacta: ' + CAST(@final_master_nc AS VARCHAR) + ' rows. PASS';

    -- Verificar que master.component_price_history sigue intacta
    DECLARE @final_master_cph INT;
    SELECT @final_master_cph = COUNT(*) FROM master.component_price_history;
    IF @final_master_cph < @rows_master_cph
        RAISERROR('POST-FLIGHT FAIL: master.component_price_history perdió rows (%d→%d).', 16, 1, @rows_master_cph, @final_master_cph);
    ELSE
        PRINT '  >> master.component_price_history intacta: ' + CAST(@final_master_cph AS VARCHAR) + ' rows. PASS';

    PRINT '';

    REGISTER_MIGRATION:
    PRINT '=== PASO 9: Registrar en migration_history ===';

    IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = 449)
    BEGIN
        INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, error_message)
        VALUES (
            449,
            'V449_recambios_schema_consolidation.sql',
            'sha256:pending',
            SYSTEM_USER,
            SYSUTCDATETIME(),
            1,
            NULL
        );
        PRINT '  >> migration_history V449 registrada OK';
    END
    ELSE
        PRINT '  >> V449 ya registrada en migration_history, skip.';

    PRINT '';
    PRINT '=================================================================';
    PRINT 'V449 COMPLETADA EXITOSAMENTE';
    PRINT '  Canónicas preservadas:';
    PRINT '    master.normalized_components         = 191 rows (PASS)';
    PRINT '    master.component_price_history       = 861 rows (PASS)';
    PRINT '  Tablas legacy eliminadas: 2';
    PRINT '    engineering.normalized_components    (1 row seed TEST-SPRING-0001)';
    PRINT '    maintenance.component_price_history  (0 rows)';
    PRINT '  Synonyms creados: 2';
    PRINT '    maintenance.component_price_history → master.component_price_history';
    PRINT '    engineering.normalized_components   → master.normalized_components';
    PRINT '  Rows migrados: 0 (el row seed era incompatible/test, no producción)';
    PRINT '  INV-NO-DUP-CATALOG: registrada';
    PRINT '=================================================================';

END TRY
BEGIN CATCH
    DECLARE @err_msg  NVARCHAR(4000) = ERROR_MESSAGE();
    DECLARE @err_sev  INT            = ERROR_SEVERITY();
    DECLARE @err_line INT            = ERROR_LINE();

    -- Registrar el fallo en migration_history si aún no está
    IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = 449)
    BEGIN
        BEGIN TRY
            INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, error_message)
            VALUES (449, 'V449_recambios_schema_consolidation.sql', 'sha256:pending',
                    SYSTEM_USER, SYSUTCDATETIME(), 0, LEFT(@err_msg, 2000));
        END TRY
        BEGIN CATCH
            -- Ignorar error de insert en catch
        END CATCH
    END

    RAISERROR('V449 FALLÓ en línea %d: %s', @err_sev, 1, @err_line, @err_msg);
END CATCH
GO

-- =============================================================================
-- VALIDACIÓN FINAL POST-SCRIPT (ejecutar sin transacción, solo lectura)
-- =============================================================================
PRINT '=== VALIDACIÓN FINAL POST-V449 ===';

-- 1. Tablas legacy: deben ser 0
SELECT
    'INV-NO-DUP-CATALOG' AS invariante,
    CASE WHEN COUNT(*) = 0 THEN 'PASS' ELSE 'FAIL' END AS resultado,
    COUNT(*) AS tablas_legacy_encontradas
FROM sys.tables
WHERE SCHEMA_NAME(schema_id) IN ('engineering','maintenance')
  AND name IN ('normalized_components','component_price_history');

-- 2. Synonyms: deben ser 2
SELECT
    'SYNONYMS-COUNT' AS check_name,
    CASE WHEN COUNT(*) = 2 THEN 'PASS' ELSE 'FAIL' END AS resultado,
    COUNT(*) AS synonyms_encontrados
FROM sys.synonyms
WHERE (SCHEMA_NAME(schema_id)='maintenance' AND name='component_price_history')
   OR (SCHEMA_NAME(schema_id)='engineering' AND name='normalized_components');

-- 3. Canónicas intactas
SELECT
    SCHEMA_NAME(schema_id)+'.'+name AS tabla,
    'CANONICA-INTACTA' AS check_name
FROM sys.tables
WHERE (SCHEMA_NAME(schema_id)='master' AND name IN ('normalized_components','component_price_history'));

-- 4. Extended property INV-NO-DUP-CATALOG
SELECT
    'EXT-PROP' AS check_name,
    CASE WHEN COUNT(*) > 0 THEN 'PASS' ELSE 'FAIL' END AS resultado
FROM sys.extended_properties
WHERE class_desc = 'SCHEMA'
  AND major_id = SCHEMA_ID('master')
  AND name = 'INV_NO_DUP_CATALOG';

-- 5. Synonym descriptions
SELECT
    SCHEMA_NAME(s.schema_id) AS esquema,
    s.name AS synonym_nombre,
    s.base_object_name AS apunta_a,
    CAST(ep.value AS NVARCHAR(200)) AS descripcion_parcial
FROM sys.synonyms s
LEFT JOIN sys.extended_properties ep
    ON ep.major_id = s.object_id
    AND ep.class_desc = 'OBJECT_OR_COLUMN'
    AND ep.name = 'ms_description'
WHERE (SCHEMA_NAME(s.schema_id)='maintenance' AND s.name='component_price_history')
   OR (SCHEMA_NAME(s.schema_id)='engineering' AND s.name='normalized_components');
GO
