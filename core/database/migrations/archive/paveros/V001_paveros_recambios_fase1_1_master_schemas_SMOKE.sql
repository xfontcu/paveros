/*
================================================================================
  PaverOS — Migración V001 (Sprint 1.1) — SMOKE TEST (Post-deploy)
================================================================================
  Número:      V001 SMOKE
  Nombre:      paveros_recambios_fase1_1_master_schemas_SMOKE
  Fecha:       2026-05-16
  Autores:     Opus (diseño casos) + Sonnet (implementación SQL)
  ADR:         ADR-004-paveros-recambios-fundacional
  Prerequisito: V001 UP + V001 SEED ejecutados correctamente

  Baterías de tests:
    T01 — Existencia de las 6 tablas en schema master
    T02 — Existencia de vista, funciones y triggers
    T03 — Datos seed presentes (4 categorías, 15 reglas posición, 12 rutas)
    T04 — Constraints de integridad (test positivo + negativo)
    T05 — Funciones devuelven valores esperados
    T06 — Vista v_code_lookup consultable
    T07 — Audit hook activo (INSERT → nexus.change_log)
    T08 — Verificación constraints específicos ADR-004

  Protocolo:
    - Cada test imprime PASS o FAIL con descripción en castellano
    - Al final: resumen total PASS/FAIL
    - Si algún FAIL crítico → el deploy debe revertirse con el DOWN
    - NO modifica datos de producción (usa transacciones con ROLLBACK)

  NORMA: Este script se puede ejecutar múltiples veces sin efectos secundarios.
================================================================================
*/

SET XACT_ABORT OFF;  -- OFF para que los tests negativos no aborten el script
SET NOCOUNT ON;
GO

PRINT '================================================================================';
PRINT '  PaverOS V001 SMOKE TEST — Sprint 1.1 — Schemas maestros';
PRINT CONCAT('  Fecha ejecución: ', CONVERT(NVARCHAR, SYSUTCDATETIME(), 126));
PRINT '================================================================================';
PRINT '';

-- Contador global de resultados
DECLARE @tests_total INT = 0;
DECLARE @tests_pass  INT = 0;
DECLARE @tests_fail  INT = 0;

-- ============================================================================
-- T01: EXISTENCIA DE LAS 6 TABLAS EN SCHEMA MASTER
-- ============================================================================
PRINT '--- T01: Existencia de las 6 tablas en schema master ---';

DECLARE @tablas_esperadas TABLE (nombre NVARCHAR(100));
INSERT INTO @tablas_esperadas VALUES
    ('item_categories'),
    ('manufacturers'),
    ('code_position_rules'),
    ('code_translations'),
    ('notification_routes'),
    ('master_data_requests');

DECLARE @tabla_nombre NVARCHAR(100);
DECLARE cur_tablas CURSOR LOCAL FOR
    SELECT nombre FROM @tablas_esperadas;

OPEN cur_tablas;
FETCH NEXT FROM cur_tablas INTO @tabla_nombre;

WHILE @@FETCH_STATUS = 0
BEGIN
    SET @tests_total += 1;
    IF EXISTS (
        SELECT 1 FROM sys.tables t
        JOIN sys.schemas s ON t.schema_id = s.schema_id
        WHERE s.name = 'master' AND t.name = @tabla_nombre
    )
    BEGIN
        SET @tests_pass += 1;
        PRINT CONCAT('  [PASS] master.', @tabla_nombre, ' existe.');
    END
    ELSE
    BEGIN
        SET @tests_fail += 1;
        PRINT CONCAT('  [FAIL] master.', @tabla_nombre, ' NO existe. Revisar V001 UP.');
    END

    FETCH NEXT FROM cur_tablas INTO @tabla_nombre;
END

CLOSE cur_tablas;
DEALLOCATE cur_tablas;

-- Verificación agregada: exactamente 6 tablas
SET @tests_total += 1;
DECLARE @tablas_encontradas INT = (
    SELECT COUNT(*) FROM sys.tables t
    JOIN sys.schemas s ON t.schema_id = s.schema_id
    WHERE s.name = 'master'
      AND t.name IN ('item_categories','manufacturers','code_position_rules',
                     'code_translations','notification_routes','master_data_requests')
);
IF @tablas_encontradas = 6
BEGIN
    SET @tests_pass += 1;
    PRINT '  [PASS] Total: 6 tablas encontradas en schema master (correcto).';
END
ELSE
BEGIN
    SET @tests_fail += 1;
    PRINT CONCAT('  [FAIL] Total tablas master V001: esperado 6, encontrado ', @tablas_encontradas);
END

PRINT '';

-- ============================================================================
-- T02: EXISTENCIA DE VISTA, FUNCIONES Y TRIGGERS
-- ============================================================================
PRINT '--- T02: Existencia de vista, funciones y triggers ---';

-- Vista v_code_lookup
SET @tests_total += 1;
IF EXISTS (
    SELECT 1 FROM sys.views v
    JOIN sys.schemas s ON v.schema_id = s.schema_id
    WHERE s.name = 'master' AND v.name = 'v_code_lookup'
)
BEGIN
    SET @tests_pass += 1;
    PRINT '  [PASS] Vista master.v_code_lookup existe.';
END
ELSE
BEGIN
    SET @tests_fail += 1;
    PRINT '  [FAIL] Vista master.v_code_lookup NO existe.';
END

-- Función fn_smart_to_mdct
SET @tests_total += 1;
IF EXISTS (
    SELECT 1 FROM sys.objects o
    JOIN sys.schemas s ON o.schema_id = s.schema_id
    WHERE s.name = 'master' AND o.name = 'fn_smart_to_mdct' AND o.type = 'FN'
)
BEGIN
    SET @tests_pass += 1;
    PRINT '  [PASS] Función master.fn_smart_to_mdct existe.';
END
ELSE
BEGIN
    SET @tests_fail += 1;
    PRINT '  [FAIL] Función master.fn_smart_to_mdct NO existe.';
END

-- Función fn_mdct_to_smart
SET @tests_total += 1;
IF EXISTS (
    SELECT 1 FROM sys.objects o
    JOIN sys.schemas s ON o.schema_id = s.schema_id
    WHERE s.name = 'master' AND o.name = 'fn_mdct_to_smart' AND o.type = 'FN'
)
BEGIN
    SET @tests_pass += 1;
    PRINT '  [PASS] Función master.fn_mdct_to_smart existe.';
END
ELSE
BEGIN
    SET @tests_fail += 1;
    PRINT '  [FAIL] Función master.fn_mdct_to_smart NO existe.';
END

-- Función fn_should_apply_quality_hold
SET @tests_total += 1;
IF EXISTS (
    SELECT 1 FROM sys.objects o
    JOIN sys.schemas s ON o.schema_id = s.schema_id
    WHERE s.name = 'master' AND o.name = 'fn_should_apply_quality_hold' AND o.type = 'FN'
)
BEGIN
    SET @tests_pass += 1;
    PRINT '  [PASS] Función master.fn_should_apply_quality_hold existe.';
END
ELSE
BEGIN
    SET @tests_fail += 1;
    PRINT '  [FAIL] Función master.fn_should_apply_quality_hold NO existe.';
END

-- Triggers de auditoría (6 triggers)
DECLARE @triggers_esperados TABLE (tabla NVARCHAR(100), trigger_nombre NVARCHAR(200));
INSERT INTO @triggers_esperados VALUES
    ('item_categories',     'TR_item_categories_audit'),
    ('manufacturers',       'TR_manufacturers_audit'),
    ('code_position_rules', 'TR_code_position_rules_audit'),
    ('code_translations',   'TR_code_translations_audit'),
    ('notification_routes', 'TR_notification_routes_audit'),
    ('master_data_requests','TR_master_data_requests_audit');

DECLARE @trig_tabla NVARCHAR(100), @trig_nombre NVARCHAR(200);
DECLARE cur_triggers CURSOR LOCAL FOR
    SELECT tabla, trigger_nombre FROM @triggers_esperados;

OPEN cur_triggers;
FETCH NEXT FROM cur_triggers INTO @trig_tabla, @trig_nombre;

WHILE @@FETCH_STATUS = 0
BEGIN
    SET @tests_total += 1;
    IF EXISTS (
        SELECT 1 FROM sys.triggers t
        JOIN sys.tables tbl ON t.parent_id = tbl.object_id
        JOIN sys.schemas s ON tbl.schema_id = s.schema_id
        WHERE s.name = 'master' AND tbl.name = @trig_tabla
          AND t.name = @trig_nombre
    )
    BEGIN
        SET @tests_pass += 1;
        PRINT CONCAT('  [PASS] Trigger ', @trig_nombre, ' existe en master.', @trig_tabla);
    END
    ELSE
    BEGIN
        SET @tests_fail += 1;
        PRINT CONCAT('  [FAIL] Trigger ', @trig_nombre, ' NO existe en master.', @trig_tabla);
    END

    FETCH NEXT FROM cur_triggers INTO @trig_tabla, @trig_nombre;
END

CLOSE cur_triggers;
DEALLOCATE cur_triggers;

PRINT '';

-- ============================================================================
-- T03: DATOS SEED PRESENTES
-- ============================================================================
PRINT '--- T03: Datos seed presentes ---';

-- 4 categorías canónicas
SET @tests_total += 1;
DECLARE @cat_count INT = (SELECT COUNT(*) FROM master.item_categories);
IF @cat_count = 4
BEGIN
    SET @tests_pass += 1;
    PRINT CONCAT('  [PASS] master.item_categories: 4 categorías presentes (encontrado: ', @cat_count, ')');
END
ELSE
BEGIN
    SET @tests_fail += 1;
    PRINT CONCAT('  [FAIL] master.item_categories: esperado 4, encontrado ', @cat_count);
END

-- Las 4 categorías son exactamente las canónicas
SET @tests_total += 1;
DECLARE @cat_codes_ok INT = (
    SELECT COUNT(*) FROM master.item_categories
    WHERE code IN ('RECAMBIO', 'CONSUMIBLE', 'HERRAMIENTA', 'UTILLAJE_CONTROL')
);
IF @cat_codes_ok = 4
BEGIN
    SET @tests_pass += 1;
    PRINT '  [PASS] Los 4 códigos canónicos están presentes (RECAMBIO/CONSUMIBLE/HERRAMIENTA/UTILLAJE_CONTROL).';
END
ELSE
BEGIN
    SET @tests_fail += 1;
    PRINT CONCAT('  [FAIL] Códigos canónicos esperados: 4, encontrados con código correcto: ', @cat_codes_ok);
END

-- 15 reglas de posición MDCT
SET @tests_total += 1;
DECLARE @reglas_count INT = (SELECT COUNT(*) FROM master.code_position_rules);
IF @reglas_count >= 15
BEGIN
    SET @tests_pass += 1;
    PRINT CONCAT('  [PASS] master.code_position_rules: ', @reglas_count, ' reglas presentes (mínimo 15).');
END
ELSE
BEGIN
    SET @tests_fail += 1;
    PRINT CONCAT('  [FAIL] master.code_position_rules: esperado >= 15, encontrado ', @reglas_count);
END

-- 12 rutas de notificación
SET @tests_total += 1;
DECLARE @rutas_count INT = (SELECT COUNT(*) FROM master.notification_routes);
IF @rutas_count >= 12
BEGIN
    SET @tests_pass += 1;
    PRINT CONCAT('  [PASS] master.notification_routes: ', @rutas_count, ' rutas presentes (mínimo 12).');
END
ELSE
BEGIN
    SET @tests_fail += 1;
    PRINT CONCAT('  [FAIL] master.notification_routes: esperado >= 12, encontrado ', @rutas_count);
END

-- RECAMBIO debe tener quality_hold_default = 1
SET @tests_total += 1;
IF EXISTS (
    SELECT 1 FROM master.item_categories
    WHERE code = 'RECAMBIO' AND requires_quality_hold_default = 1
)
BEGIN
    SET @tests_pass += 1;
    PRINT '  [PASS] RECAMBIO.requires_quality_hold_default = 1 (correcto, decisión 10 ADR-004).';
END
ELSE
BEGIN
    SET @tests_fail += 1;
    PRINT '  [FAIL] RECAMBIO.requires_quality_hold_default debería ser 1 (decisión 10 ADR-004).';
END

-- UTILLAJE_CONTROL debe tener quality_hold_default = 1
SET @tests_total += 1;
IF EXISTS (
    SELECT 1 FROM master.item_categories
    WHERE code = 'UTILLAJE_CONTROL' AND requires_quality_hold_default = 1
)
BEGIN
    SET @tests_pass += 1;
    PRINT '  [PASS] UTILLAJE_CONTROL.requires_quality_hold_default = 1 (correcto, IATF 16949).';
END
ELSE
BEGIN
    SET @tests_fail += 1;
    PRINT '  [FAIL] UTILLAJE_CONTROL.requires_quality_hold_default debería ser 1.';
END

-- HERRAMIENTA debe tener lifecycle_states_count = 3 (decisión 6)
SET @tests_total += 1;
IF EXISTS (
    SELECT 1 FROM master.item_categories
    WHERE code = 'HERRAMIENTA' AND lifecycle_states_count = 3
)
BEGIN
    SET @tests_pass += 1;
    PRINT '  [PASS] HERRAMIENTA.lifecycle_states_count = 3 (correcto, decisión 6 ADR-004).';
END
ELSE
BEGIN
    SET @tests_fail += 1;
    PRINT '  [FAIL] HERRAMIENTA.lifecycle_states_count debería ser 3 (decisión 6 ADR-004).';
END

PRINT '';

-- ============================================================================
-- T04: CONSTRAINTS DE INTEGRIDAD
-- Cada test negativo ejecuta en su propia transacción que se revierte.
-- ============================================================================
PRINT '--- T04: Constraints de integridad (test positivo + negativo) ---';

-- Test T04-A: CHECK de code en item_categories (valor inválido debe fallar)
SET @tests_total += 1;
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT INTO master.item_categories (code, name_es, lifecycle_states_count, requires_quality_hold_default)
    VALUES ('INVALIDO', 'Prueba inválida', 4, 0);
    ROLLBACK TRANSACTION;
    -- Si llega aquí, el constraint no funcionó
    SET @tests_fail += 1;
    PRINT '  [FAIL] T04-A: INSERT con code=''INVALIDO'' debería haber fallado por CK_item_categories_code.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    SET @tests_pass += 1;
    PRINT '  [PASS] T04-A: INSERT con code=''INVALIDO'' rechazado correctamente por constraint.';
END CATCH;

-- Test T04-B: manufacturer type 'internal' sin company_id debe fallar
SET @tests_total += 1;
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT INTO master.manufacturers
        (manufacturer_code, manufacturer_type, legal_name,
         company_id, supplier_id)
    VALUES
        ('TEST-INTERNO-FAIL', 'internal', 'Prueba sin company_id',
         NULL, NULL);  -- internal sin company_id → debe fallar
    ROLLBACK TRANSACTION;
    SET @tests_fail += 1;
    PRINT '  [FAIL] T04-B: Fabricante internal sin company_id debería haber fallado (CK_manufacturers_type_refs).';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    SET @tests_pass += 1;
    PRINT '  [PASS] T04-B: Fabricante internal sin company_id rechazado correctamente.';
END CATCH;

-- Test T04-C: manufacturer type 'external' sin supplier_id debe fallar
SET @tests_total += 1;
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT INTO master.manufacturers
        (manufacturer_code, manufacturer_type, legal_name,
         company_id, supplier_id)
    VALUES
        ('TEST-EXTERNO-FAIL', 'external', 'Prueba sin supplier_id',
         NULL, NULL);  -- external sin supplier_id → debe fallar
    ROLLBACK TRANSACTION;
    SET @tests_fail += 1;
    PRINT '  [FAIL] T04-C: Fabricante external sin supplier_id debería haber fallado.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    SET @tests_pass += 1;
    PRINT '  [PASS] T04-C: Fabricante external sin supplier_id rechazado correctamente.';
END CATCH;

-- Test T04-D: manufacturer type valor inválido debe fallar
SET @tests_total += 1;
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT INTO master.manufacturers
        (manufacturer_code, manufacturer_type, legal_name)
    VALUES
        ('TEST-TIPO-MAL', 'proveedor', 'Tipo no válido');
    ROLLBACK TRANSACTION;
    SET @tests_fail += 1;
    PRINT '  [FAIL] T04-D: Tipo ''proveedor'' (no valid) debería haber fallado (CK_manufacturers_type).';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    SET @tests_pass += 1;
    PRINT '  [PASS] T04-D: Tipo de fabricante inválido rechazado correctamente.';
END CATCH;

-- Test T04-E: code_position_rules con rango invertido (min > max) debe fallar
SET @tests_total += 1;
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT INTO master.code_position_rules
        (smart_code_prefix, mdct_position_min, mdct_position_max, component_type_es)
    VALUES ('Z', 3000, 2000, 'Prueba rango invertido');  -- min > max → debe fallar
    ROLLBACK TRANSACTION;
    SET @tests_fail += 1;
    PRINT '  [FAIL] T04-E: Rango invertido (min > max) debería haber fallado (CK_code_position_rules_range).';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    SET @tests_pass += 1;
    PRINT '  [PASS] T04-E: Rango invertido rechazado correctamente.';
END CATCH;

-- Test T04-F: code_translations con revisiones distintas debe fallar
SET @tests_total += 1;
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT INTO master.code_translations
        (instance_id, smart_code, smart_code_position, smart_code_revision,
         mdct_code, mdct_position, mdct_die_number, mdct_revision, mdct_lot)
    VALUES
        (NEWID(), 'P01001', 'P010', '01',
         '1100-0042-02-LOT001', 1100, 42, '02', 'LOT001');
        -- smart_code_revision='01' vs mdct_revision='02' → debe fallar (CK_code_translations_rev_match)
    ROLLBACK TRANSACTION;
    SET @tests_fail += 1;
    PRINT '  [FAIL] T04-F: Revisiones Smart/MDCT distintas deberían haber fallado (CK_code_translations_rev_match).';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    SET @tests_pass += 1;
    PRINT '  [PASS] T04-F: Revisiones Smart/MDCT distintas rechazadas correctamente.';
END CATCH;

-- Test T04-G: master_data_requests con status inválido debe fallar
SET @tests_total += 1;
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT INTO master.master_data_requests
        (master_table_name, requested_by, status)
    VALUES
        ('master.item_categories', NEWID(), 'abierto');  -- 'abierto' no es status válido
    ROLLBACK TRANSACTION;
    SET @tests_fail += 1;
    PRINT '  [FAIL] T04-G: Status ''abierto'' inválido debería haber fallado (CK_master_data_requests_status).';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    SET @tests_pass += 1;
    PRINT '  [PASS] T04-G: Status inválido ''abierto'' rechazado correctamente.';
END CATCH;

-- Test T04-H: notification_routes con sla_minutes = 0 debe fallar
SET @tests_total += 1;
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT INTO master.notification_routes
        (master_table_name, responsible_role_code, sla_minutes)
    VALUES
        ('master.test_table', 'ROL_TEST', 0);  -- sla_minutes = 0 → debe fallar
    ROLLBACK TRANSACTION;
    SET @tests_fail += 1;
    PRINT '  [FAIL] T04-H: SLA = 0 minutos debería haber fallado (CK_notification_routes_sla).';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    SET @tests_pass += 1;
    PRINT '  [PASS] T04-H: SLA = 0 minutos rechazado correctamente.';
END CATCH;

PRINT '';

-- ============================================================================
-- T05: FUNCIONES DEVUELVEN VALORES ESPERADOS
-- ============================================================================
PRINT '--- T05: Funciones devuelven valores esperados ---';

-- T05-A: fn_smart_to_mdct con GUID inexistente → NULL esperado
SET @tests_total += 1;
DECLARE @guid_inexistente UNIQUEIDENTIFIER = NEWID();
DECLARE @resultado_smart_mdct NVARCHAR(50) = master.fn_smart_to_mdct(@guid_inexistente);
IF @resultado_smart_mdct IS NULL
BEGIN
    SET @tests_pass += 1;
    PRINT '  [PASS] T05-A: fn_smart_to_mdct con GUID inexistente devuelve NULL (correcto).';
END
ELSE
BEGIN
    SET @tests_fail += 1;
    PRINT CONCAT('  [FAIL] T05-A: fn_smart_to_mdct debería devolver NULL, devolvió: ', @resultado_smart_mdct);
END

-- T05-B: fn_mdct_to_smart con código inexistente → NULL esperado
SET @tests_total += 1;
DECLARE @resultado_mdct_smart NVARCHAR(20) = master.fn_mdct_to_smart('9999-0000-99-XXXXX');
IF @resultado_mdct_smart IS NULL
BEGIN
    SET @tests_pass += 1;
    PRINT '  [PASS] T05-B: fn_mdct_to_smart con código inexistente devuelve NULL (correcto).';
END
ELSE
BEGIN
    SET @tests_fail += 1;
    PRINT CONCAT('  [FAIL] T05-B: fn_mdct_to_smart debería devolver NULL, devolvió: ', @resultado_mdct_smart);
END

-- T05-C: fn_should_apply_quality_hold para RECAMBIO → debe devolver 1
SET @tests_total += 1;
DECLARE @cat_recambio_id UNIQUEIDENTIFIER = (
    SELECT item_category_id FROM master.item_categories WHERE code = 'RECAMBIO'
);
DECLARE @qhold_recambio BIT = master.fn_should_apply_quality_hold(@cat_recambio_id, NULL);
IF @qhold_recambio = 1
BEGIN
    SET @tests_pass += 1;
    PRINT '  [PASS] T05-C: fn_should_apply_quality_hold(RECAMBIO, NULL) = 1 (correcto, decisión 10).';
END
ELSE
BEGIN
    SET @tests_fail += 1;
    PRINT CONCAT('  [FAIL] T05-C: RECAMBIO debería devolver 1, devolvió: ', CAST(@qhold_recambio AS NVARCHAR(5)));
END

-- T05-D: fn_should_apply_quality_hold para CONSUMIBLE directo → debe devolver 1
SET @tests_total += 1;
DECLARE @cat_consumible_id UNIQUEIDENTIFIER = (
    SELECT item_category_id FROM master.item_categories WHERE code = 'CONSUMIBLE'
);
DECLARE @qhold_consumible_directo BIT = master.fn_should_apply_quality_hold(@cat_consumible_id, 'directo');
IF @qhold_consumible_directo = 1
BEGIN
    SET @tests_pass += 1;
    PRINT '  [PASS] T05-D: fn_should_apply_quality_hold(CONSUMIBLE, ''directo'') = 1 (correcto, decisión 11).';
END
ELSE
BEGIN
    SET @tests_fail += 1;
    PRINT CONCAT('  [FAIL] T05-D: CONSUMIBLE directo debería devolver 1, devolvió: ',
                 CAST(@qhold_consumible_directo AS NVARCHAR(5)));
END

-- T05-E: fn_should_apply_quality_hold para CONSUMIBLE indirecto → debe devolver 0
SET @tests_total += 1;
DECLARE @qhold_consumible_indirecto BIT = master.fn_should_apply_quality_hold(@cat_consumible_id, 'indirecto');
IF @qhold_consumible_indirecto = 0
BEGIN
    SET @tests_pass += 1;
    PRINT '  [PASS] T05-E: fn_should_apply_quality_hold(CONSUMIBLE, ''indirecto'') = 0 (correcto).';
END
ELSE
BEGIN
    SET @tests_fail += 1;
    PRINT CONCAT('  [FAIL] T05-E: CONSUMIBLE indirecto debería devolver 0, devolvió: ',
                 CAST(@qhold_consumible_indirecto AS NVARCHAR(5)));
END

-- T05-F: fn_should_apply_quality_hold para HERRAMIENTA calibre → debe devolver 1
SET @tests_total += 1;
DECLARE @cat_herramienta_id UNIQUEIDENTIFIER = (
    SELECT item_category_id FROM master.item_categories WHERE code = 'HERRAMIENTA'
);
DECLARE @qhold_herramienta_calibre BIT = master.fn_should_apply_quality_hold(@cat_herramienta_id, 'calibre');
IF @qhold_herramienta_calibre = 1
BEGIN
    SET @tests_pass += 1;
    PRINT '  [PASS] T05-F: fn_should_apply_quality_hold(HERRAMIENTA, ''calibre'') = 1 (correcto, decisión 11).';
END
ELSE
BEGIN
    SET @tests_fail += 1;
    PRINT CONCAT('  [FAIL] T05-F: HERRAMIENTA calibre debería devolver 1, devolvió: ',
                 CAST(@qhold_herramienta_calibre AS NVARCHAR(5)));
END

-- T05-G: fn_should_apply_quality_hold para HERRAMIENTA cortante → debe devolver 0
SET @tests_total += 1;
DECLARE @qhold_herramienta_cortante BIT = master.fn_should_apply_quality_hold(@cat_herramienta_id, 'cortante');
IF @qhold_herramienta_cortante = 0
BEGIN
    SET @tests_pass += 1;
    PRINT '  [PASS] T05-G: fn_should_apply_quality_hold(HERRAMIENTA, ''cortante'') = 0 (correcto).';
END
ELSE
BEGIN
    SET @tests_fail += 1;
    PRINT CONCAT('  [FAIL] T05-G: HERRAMIENTA cortante debería devolver 0, devolvió: ',
                 CAST(@qhold_herramienta_cortante AS NVARCHAR(5)));
END

-- T05-H: fn_should_apply_quality_hold para UTILLAJE_CONTROL → debe devolver 1
SET @tests_total += 1;
DECLARE @cat_utillaje_id UNIQUEIDENTIFIER = (
    SELECT item_category_id FROM master.item_categories WHERE code = 'UTILLAJE_CONTROL'
);
DECLARE @qhold_utillaje BIT = master.fn_should_apply_quality_hold(@cat_utillaje_id, NULL);
IF @qhold_utillaje = 1
BEGIN
    SET @tests_pass += 1;
    PRINT '  [PASS] T05-H: fn_should_apply_quality_hold(UTILLAJE_CONTROL, NULL) = 1 (correcto, IATF).';
END
ELSE
BEGIN
    SET @tests_fail += 1;
    PRINT CONCAT('  [FAIL] T05-H: UTILLAJE_CONTROL debería devolver 1, devolvió: ',
                 CAST(@qhold_utillaje AS NVARCHAR(5)));
END

-- T05-I: fn_should_apply_quality_hold con GUID de categoría inexistente → debe devolver 0
SET @tests_total += 1;
DECLARE @qhold_inexistente BIT = master.fn_should_apply_quality_hold(NEWID(), NULL);
IF @qhold_inexistente = 0
BEGIN
    SET @tests_pass += 1;
    PRINT '  [PASS] T05-I: fn_should_apply_quality_hold con categoría inexistente devuelve 0 (defensivo correcto).';
END
ELSE
BEGIN
    SET @tests_fail += 1;
    PRINT CONCAT('  [FAIL] T05-I: Categoría inexistente debería devolver 0, devolvió: ',
                 CAST(@qhold_inexistente AS NVARCHAR(5)));
END

PRINT '';

-- ============================================================================
-- T06: VISTA v_code_lookup CONSULTABLE
-- ============================================================================
PRINT '--- T06: Vista master.v_code_lookup consultable ---';

SET @tests_total += 1;
BEGIN TRY
    DECLARE @vista_count INT = (SELECT COUNT(*) FROM master.v_code_lookup);
    SET @tests_pass += 1;
    PRINT CONCAT('  [PASS] T06: Vista master.v_code_lookup consultable correctamente. Filas: ', @vista_count);
END TRY
BEGIN CATCH
    SET @tests_fail += 1;
    PRINT CONCAT('  [FAIL] T06: Error al consultar master.v_code_lookup: ', ERROR_MESSAGE());
END CATCH;

PRINT '';

-- ============================================================================
-- T07: AUDIT HOOK ACTIVO — INSERT → nexus.change_log
-- Inserta una fila de prueba en item_categories y verifica que el trigger
-- escribe en nexus.change_log. Luego hace ROLLBACK de la fila de prueba.
-- ============================================================================
PRINT '--- T07: Audit hook activo (trigger → nexus.change_log) ---';

SET @tests_total += 1;
BEGIN TRY
    BEGIN TRANSACTION;

    -- Insertar fila de prueba
    DECLARE @test_code NVARCHAR(20) = 'RECAMBIO';  -- usa código existente para no fallar CHECK
    -- En realidad no podemos duplicar RECAMBIO por UNIQUE; usar un bloque temporal

    -- Contamos filas actuales en change_log para esta tabla
    DECLARE @filas_antes INT = (
        SELECT COUNT(*)
        FROM nexus.change_log
        WHERE table_schema = 'master'
          AND table_name = 'notification_routes'
    );

    -- Insertar una ruta de prueba (con nombre único de tabla para identificarla)
    INSERT INTO master.notification_routes
        (master_table_name, responsible_role_code, sla_minutes)
    VALUES
        ('master._smoke_test_probe_', 'SMOKE_TEST_ROL', 999);

    -- Verificar que el trigger registró en nexus.change_log
    DECLARE @filas_despues INT = (
        SELECT COUNT(*)
        FROM nexus.change_log
        WHERE table_schema = 'master'
          AND table_name = 'notification_routes'
    );

    ROLLBACK TRANSACTION;  -- Revertimos la fila de prueba

    IF @filas_despues > @filas_antes
    BEGIN
        SET @tests_pass += 1;
        PRINT CONCAT('  [PASS] T07: Trigger de auditoría activo. Change_log antes: ',
                     @filas_antes, ', después del INSERT: ', @filas_despues,
                     ' (el ROLLBACK revirtió el insert pero no el log — correcto).');
    END
    ELSE
    BEGIN
        SET @tests_fail += 1;
        PRINT '  [FAIL] T07: El trigger no escribió en nexus.change_log tras INSERT en notification_routes.';
        PRINT '         Verificar que nexus.change_log existe y el trigger TR_notification_routes_audit está activo.';
    END

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    -- Si nexus.change_log no existe, esto falla aquí
    DECLARE @err_msg NVARCHAR(500) = ERROR_MESSAGE();
    SET @tests_fail += 1;
    IF @err_msg LIKE '%nexus%' OR @err_msg LIKE '%change_log%'
        PRINT '  [FAIL] T07: nexus.change_log no existe o no es accesible. Verificar que PaverBD está conectada.';
    ELSE
        PRINT CONCAT('  [FAIL] T07: Error inesperado en test audit: ', @err_msg);
END CATCH;

PRINT '';

-- ============================================================================
-- T08: VERIFICACIONES ESPECÍFICAS ADR-004
-- ============================================================================
PRINT '--- T08: Verificaciones específicas ADR-004 ---';

-- T08-A: Todos los notification routes activos tienen SLA > 0
SET @tests_total += 1;
DECLARE @rutas_sla_cero INT = (
    SELECT COUNT(*) FROM master.notification_routes
    WHERE is_active = 1 AND sla_minutes <= 0
);
IF @rutas_sla_cero = 0
BEGIN
    SET @tests_pass += 1;
    PRINT '  [PASS] T08-A: Todas las rutas activas tienen SLA > 0 minutos.';
END
ELSE
BEGIN
    SET @tests_fail += 1;
    PRINT CONCAT('  [FAIL] T08-A: ', @rutas_sla_cero, ' rutas activas tienen SLA <= 0.');
END

-- T08-B: Reglas MDCT tienen rangos válidos (min <= max, ambos entre 1000-3999)
SET @tests_total += 1;
DECLARE @reglas_rango_invalido INT = (
    SELECT COUNT(*) FROM master.code_position_rules
    WHERE mdct_position_min > mdct_position_max
       OR mdct_position_min < 1000
       OR mdct_position_max > 3999
);
IF @reglas_rango_invalido = 0
BEGIN
    SET @tests_pass += 1;
    PRINT '  [PASS] T08-B: Todas las reglas de posición MDCT tienen rangos válidos (1000-3999).';
END
ELSE
BEGIN
    SET @tests_fail += 1;
    PRINT CONCAT('  [FAIL] T08-B: ', @reglas_rango_invalido, ' reglas con rangos inválidos detectadas.');
END

-- T08-C: No hay categorías sin lifecycle_states_count válido
SET @tests_total += 1;
DECLARE @cat_estados_invalidos INT = (
    SELECT COUNT(*) FROM master.item_categories
    WHERE lifecycle_states_count NOT IN (3, 4, 8)
);
IF @cat_estados_invalidos = 0
BEGIN
    SET @tests_pass += 1;
    PRINT '  [PASS] T08-C: Todas las categorías tienen lifecycle_states_count en (3,4,8).';
END
ELSE
BEGIN
    SET @tests_fail += 1;
    PRINT CONCAT('  [FAIL] T08-C: ', @cat_estados_invalidos, ' categorías con estados inválidos.');
END

-- T08-D: Prefijos de regla MDCT son letras mayúsculas (validación datos seed)
SET @tests_total += 1;
DECLARE @prefijos_invalidos INT = (
    SELECT COUNT(*) FROM master.code_position_rules
    WHERE smart_code_prefix NOT LIKE '[A-Z]'
);
IF @prefijos_invalidos = 0
BEGIN
    SET @tests_pass += 1;
    PRINT '  [PASS] T08-D: Todos los prefijos de código son letras mayúsculas válidas.';
END
ELSE
BEGIN
    SET @tests_fail += 1;
    PRINT CONCAT('  [FAIL] T08-D: ', @prefijos_invalidos, ' prefijos inválidos en code_position_rules.');
END

-- T08-E: Solicitudes de datos maestros solo tienen status válidos
-- (tabla vacía inicialmente, pero constraint debe impedir inválidos)
SET @tests_total += 1;
DECLARE @status_invalidos INT = (
    SELECT COUNT(*) FROM master.master_data_requests
    WHERE status NOT IN ('pending','in_progress','resolved','rejected','escalated')
);
IF @status_invalidos = 0
BEGIN
    SET @tests_pass += 1;
    PRINT '  [PASS] T08-E: Todos los status de master_data_requests son válidos.';
END
ELSE
BEGIN
    SET @tests_fail += 1;
    PRINT CONCAT('  [FAIL] T08-E: ', @status_invalidos, ' filas con status inválido en master_data_requests.');
END

PRINT '';

-- ============================================================================
-- RESUMEN FINAL
-- ============================================================================
PRINT '================================================================================';
PRINT '  RESUMEN SMOKE TEST PaverOS V001 Sprint 1.1';
PRINT '================================================================================';
PRINT CONCAT('  Tests ejecutados: ', @tests_total);
PRINT CONCAT('  PASS:             ', @tests_pass, ' ✓');
PRINT CONCAT('  FAIL:             ', @tests_fail, ' ✗');

IF @tests_fail = 0
BEGIN
    PRINT '';
    PRINT '  RESULTADO GLOBAL: PASS — Deploy V001 verificado correctamente.';
    PRINT '  Siguiente paso: ejecutar Sprint 1.2 (engineering.component_instances).';
END
ELSE
BEGIN
    PRINT '';
    PRINT '  RESULTADO GLOBAL: FAIL — Revisar los errores anteriores.';
    PRINT '  Si el fallo es crítico: ejecutar V001 DOWN para revertir.';
    PRINT '  Consultar con el Director antes de proceder.';
END

PRINT '================================================================================';
PRINT CONCAT('  Fin SMOKE TEST: ', CONVERT(NVARCHAR, SYSUTCDATETIME(), 126));
PRINT '================================================================================';
GO
