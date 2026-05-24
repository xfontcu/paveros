/*
================================================================================
  PaverOS — Migración V004 (Sprint 1.4) — SMOKE TEST (Post-deploy)
================================================================================
  Número:      V004 SMOKE
  Nombre:      paveros_recambios_fase1_4_minimum_stock_levels_SMOKE
  Fecha:       2026-05-17
  Autores:     Opus (diseño casos) + Sonnet (implementación SQL)
  ADR:         ADR-004-paveros-recambios-fundacional
  Prerequisito: V001+V002+V003+V004 UP + V004 SEED ejecutados

  Baterías de tests:
    T01 — Estructura: tabla existe + 13 columnas correctas
    T02 — Estructura: 2 índices filtrados/no-clustered creados
    T03 — Estructura: vista v_current_min_stock consultable
    T04 — Estructura: 2 triggers existen (append-only + audit)
    T05 — Comportamiento: trigger audit registra INSERT en nexus.change_log
    T06 — Comportamiento: constraint CK_min_max rechaza max_qty < min_qty
    T07 — Comportamiento: trigger append-only (UPDATE marca old valid_to + crea new)
    T08 — Comportamiento: trigger append-only rechaza edición de histórico

  Protocolo:
    - Cada test imprime PASS o FAIL (o SKIP) en castellano
    - Al final: resumen total PASS/FAIL/SKIP
    - Si FAIL crítico → revertir con V004 DOWN
    - Tests de comportamiento usan ROLLBACK al finalizar (no dejan datos sucios)

  GUIDs SEED conocidos (documentados en V004 SEED):
    EMPRESA_PAVER_ID:  '11111111-1111-1111-1111-111111111111'
    EMPRESA_RELEM_ID:  '22222222-2222-2222-2222-222222222222'
    ITEM_PUNZON_DEMO:  '33333333-3333-3333-3333-333333333333'
    USER_RESP_MANT_ID: '44444444-4444-4444-4444-444444444444'
    LEVEL_PAVER_ID:    '55555555-5555-5555-5555-555555555555'
    LEVEL_RELEM_ID:    '66666666-6666-6666-6666-666666666666'

  NORMA: Ejecutable múltiples veces sin efectos secundarios.
================================================================================
*/

SET XACT_ABORT OFF;  -- OFF para que tests negativos no aborten el script
SET NOCOUNT ON;
GO

PRINT '================================================================================';
PRINT '  PaverOS V004 SMOKE TEST — Sprint 1.4 — Min-Max stock con role enforcement';
PRINT CONCAT('  Fecha ejecucion: ', CONVERT(NVARCHAR, SYSUTCDATETIME(), 126));
PRINT '================================================================================';
PRINT '';

-- Contadores globales de resultados
DECLARE @tests_total INT = 0;
DECLARE @tests_pass  INT = 0;
DECLARE @tests_fail  INT = 0;
DECLARE @tests_skip  INT = 0;

-- ============================================================================
-- T01: TABLA EXISTE + 13 COLUMNAS CORRECTAS
-- ============================================================================
PRINT '--- T01: Tabla master.minimum_stock_levels existe + 13 columnas ---';

SET @tests_total += 1;
IF NOT EXISTS (
    SELECT 1 FROM sys.tables t
    JOIN sys.schemas s ON t.schema_id = s.schema_id
    WHERE s.name = 'master' AND t.name = 'minimum_stock_levels'
)
BEGIN
    SET @tests_fail += 1;
    PRINT '  [FAIL] T01: master.minimum_stock_levels NO existe.';
END
ELSE
BEGIN
    DECLARE @col_count INT;
    SELECT @col_count = COUNT(*)
    FROM sys.columns
    WHERE object_id = OBJECT_ID('master.minimum_stock_levels');

    IF @col_count = 13
    BEGIN
        SET @tests_pass += 1;
        PRINT '  [PASS] T01: Tabla existe con 13 columnas (correcto).';
    END
    ELSE
    BEGIN
        SET @tests_fail += 1;
        PRINT CONCAT('  [FAIL] T01: Tabla existe pero tiene ', @col_count, ' columnas — esperadas 13.');
    END

    -- Verificar columnas clave obligatorias
    DECLARE @cols_ok BIT = 1;
    IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('master.minimum_stock_levels') AND name = 'level_id')
        SET @cols_ok = 0;
    IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('master.minimum_stock_levels') AND name = 'item_id')
        SET @cols_ok = 0;
    IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('master.minimum_stock_levels') AND name = 'company_id')
        SET @cols_ok = 0;
    IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('master.minimum_stock_levels') AND name = 'min_qty')
        SET @cols_ok = 0;
    IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('master.minimum_stock_levels') AND name = 'max_qty')
        SET @cols_ok = 0;
    IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('master.minimum_stock_levels') AND name = 'valid_to')
        SET @cols_ok = 0;
    IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('master.minimum_stock_levels') AND name = 'superseded_by')
        SET @cols_ok = 0;

    IF @cols_ok = 1
        PRINT '  [PASS] T01 (adicional): Columnas clave obligatorias verificadas (level_id, item_id, company_id, min_qty, max_qty, valid_to, superseded_by).';
    ELSE
    BEGIN
        SET @tests_fail += 1;
        SET @tests_total += 1;
        PRINT '  [FAIL] T01 (adicional): Faltan columnas clave obligatorias. Verificar DDL V004 UP.';
    END
END
PRINT '';

-- ============================================================================
-- T02: 2 ÍNDICES CREADOS (IX_vigente + IX_item)
-- ============================================================================
PRINT '--- T02: 2 índices no-clustered sobre master.minimum_stock_levels ---';

SET @tests_total += 1;
IF NOT EXISTS (
    SELECT 1 FROM sys.tables t
    JOIN sys.schemas s ON t.schema_id = s.schema_id
    WHERE s.name = 'master' AND t.name = 'minimum_stock_levels'
)
BEGIN
    SET @tests_skip += 1;
    PRINT '  [SKIP] T02: Tabla no existe — SKIP.';
END
ELSE
BEGIN
    DECLARE @ix_vigente_ok  BIT = 0;
    DECLARE @ix_item_ok     BIT = 0;
    DECLARE @ix_vigente_fil BIT = 0;

    SELECT
        @ix_vigente_ok  = MAX(CASE WHEN i.name = 'IX_minimum_stock_levels_vigente' THEN 1 ELSE 0 END),
        @ix_item_ok     = MAX(CASE WHEN i.name = 'IX_minimum_stock_levels_item'    THEN 1 ELSE 0 END),
        @ix_vigente_fil = MAX(CASE WHEN i.name = 'IX_minimum_stock_levels_vigente' AND i.has_filter = 1 THEN 1 ELSE 0 END)
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('master.minimum_stock_levels')
      AND i.type > 0;

    IF @ix_vigente_ok = 1 AND @ix_item_ok = 1
    BEGIN
        SET @tests_pass += 1;
        PRINT '  [PASS] T02: Ambos índices existen (IX_minimum_stock_levels_vigente + IX_minimum_stock_levels_item).';
        IF @ix_vigente_fil = 1
            PRINT '  [PASS] T02 (adicional): IX_minimum_stock_levels_vigente es índice filtrado (has_filter=1).';
        ELSE
            PRINT '  [WARN] T02 (adicional): IX_minimum_stock_levels_vigente NO es filtrado — verificar definición.';
    END
    ELSE
    BEGIN
        SET @tests_fail += 1;
        PRINT CONCAT('  [FAIL] T02: ix_vigente=', CAST(@ix_vigente_ok AS NVARCHAR(1)),
                     ' ix_item=', CAST(@ix_item_ok AS NVARCHAR(1)),
                     ' — esperados ambos = 1.');
    END
END
PRINT '';

-- ============================================================================
-- T03: VISTA v_current_min_stock CONSULTABLE
-- ============================================================================
PRINT '--- T03: Vista master.v_current_min_stock consultable ---';

SET @tests_total += 1;
IF NOT EXISTS (
    SELECT 1 FROM sys.views v
    JOIN sys.schemas s ON v.schema_id = s.schema_id
    WHERE s.name = 'master' AND v.name = 'v_current_min_stock'
)
BEGIN
    SET @tests_fail += 1;
    PRINT '  [FAIL] T03: Vista master.v_current_min_stock NO existe.';
END
ELSE
BEGIN
    -- Verificar consultable (sin error de sintaxis ni referencias rotas)
    BEGIN TRY
        DECLARE @vista_count INT;
        SELECT @vista_count = COUNT(*) FROM master.v_current_min_stock;
        SET @tests_pass += 1;
        PRINT CONCAT('  [PASS] T03: Vista consultable — ', @vista_count, ' filas vigentes.');
    END TRY
    BEGIN CATCH
        SET @tests_fail += 1;
        PRINT CONCAT('  [FAIL] T03: Vista existe pero falla al consultar: ', ERROR_MESSAGE());
    END CATCH;
END
PRINT '';

-- ============================================================================
-- T04: 2 TRIGGERS EXISTEN
-- ============================================================================
PRINT '--- T04: 2 triggers sobre master.minimum_stock_levels ---';

SET @tests_total += 1;
DECLARE @tr_append_ok BIT = 0;
DECLARE @tr_audit_ok  BIT = 0;

SELECT
    @tr_append_ok = MAX(CASE WHEN t.name = 'tr_paveros_minmax_append_only'  THEN 1 ELSE 0 END),
    @tr_audit_ok  = MAX(CASE WHEN t.name = 'TR_minimum_stock_levels_audit'  THEN 1 ELSE 0 END)
FROM sys.triggers t
JOIN sys.tables tbl ON t.parent_id = tbl.object_id
JOIN sys.schemas s ON tbl.schema_id = s.schema_id
WHERE s.name = 'master' AND tbl.name = 'minimum_stock_levels';

IF @tr_append_ok = 1 AND @tr_audit_ok = 1
BEGIN
    SET @tests_pass += 1;
    PRINT '  [PASS] T04: Ambos triggers existen (tr_paveros_minmax_append_only + TR_minimum_stock_levels_audit).';
END
ELSE
BEGIN
    SET @tests_fail += 1;
    PRINT CONCAT('  [FAIL] T04: tr_append_only=', CAST(@tr_append_ok AS NVARCHAR(1)),
                 ' tr_audit=', CAST(@tr_audit_ok AS NVARCHAR(1)),
                 ' — esperados ambos = 1.');
END
PRINT '';

-- ============================================================================
-- T05: TRIGGER AUDIT REGISTRA INSERT EN nexus.change_log
-- Insertar un nivel demo nuevo y verificar que aparece en change_log
-- Usa ROLLBACK al final para no dejar datos sucios
-- ============================================================================
PRINT '--- T05: Trigger audit registra INSERT en nexus.change_log ---';

SET @tests_total += 1;
BEGIN TRY
    BEGIN TRANSACTION;

    DECLARE @test_level_id  UNIQUEIDENTIFIER = NEWID();
    DECLARE @test_item_id   UNIQUEIDENTIFIER = NEWID();
    DECLARE @test_company   UNIQUEIDENTIFIER = NEWID();
    DECLARE @test_user      UNIQUEIDENTIFIER = NEWID();

    -- INSERT nuevo nivel
    INSERT INTO master.minimum_stock_levels (
        level_id, item_id, company_id, min_qty, max_qty, reorder_qty,
        set_by_user_id, rationale, valid_from, valid_to, superseded_by
    )
    VALUES (
        @test_level_id, @test_item_id, @test_company, 3.0000, 15.0000, 6.0000,
        @test_user, N'SMOKE-T05: Test trigger audit.', SYSUTCDATETIME(), NULL, NULL
    );

    -- Verificar que el change_log registró el INSERT
    IF EXISTS (
        SELECT 1 FROM nexus.change_log
        WHERE table_schema = 'master'
          AND table_name   = 'minimum_stock_levels'
          AND pk_value     = CAST(@test_level_id AS NVARCHAR(40))
          AND action_type  = 'INSERT_MINMAX'
    )
    BEGIN
        SET @tests_pass += 1;
        PRINT '  [PASS] T05: INSERT detectado en nexus.change_log con action_type=INSERT_MINMAX.';
    END
    ELSE
    BEGIN
        SET @tests_fail += 1;
        PRINT '  [FAIL] T05: INSERT no registrado en nexus.change_log. Verificar trigger TR_minimum_stock_levels_audit.';
    END

    ROLLBACK TRANSACTION;  -- Limpiar datos de test
    PRINT '  [INFO] T05: Transacción revertida (sin datos sucios).';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    SET @tests_fail += 1;
    PRINT CONCAT('  [FAIL] T05: Excepción durante test: ', ERROR_MESSAGE());
END CATCH;
PRINT '';

-- ============================================================================
-- T06: CONSTRAINT CK_min_max RECHAZA max_qty < min_qty (test negativo)
-- ============================================================================
PRINT '--- T06: Constraint CK_min_max rechaza max_qty < min_qty ---';

SET @tests_total += 1;
BEGIN TRY
    BEGIN TRANSACTION;

    -- Intento de violación: max_qty=1 < min_qty=5
    INSERT INTO master.minimum_stock_levels (
        item_id, company_id, min_qty, max_qty,
        set_by_user_id, valid_from
    )
    VALUES (
        NEWID(), NEWID(), 5.0000, 1.0000,   -- VIOLACIÓN: max < min
        NEWID(), SYSUTCDATETIME()
    );

    -- Si llegamos aquí, el constraint NO funcionó → FAIL
    ROLLBACK TRANSACTION;
    SET @tests_fail += 1;
    PRINT '  [FAIL] T06: INSERT con max_qty < min_qty NO fue rechazado. Verificar CK_minimum_stock_levels_min_max.';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    -- Error esperado = constraint violation
    IF ERROR_NUMBER() IN (547, 2627, 2601)
    BEGIN
        SET @tests_pass += 1;
        PRINT '  [PASS] T06: INSERT con max_qty(1) < min_qty(5) rechazado correctamente por CK_minimum_stock_levels_min_max.';
    END
    ELSE
    BEGIN
        SET @tests_fail += 1;
        PRINT CONCAT('  [FAIL] T06: Error inesperado (', ERROR_NUMBER(), '): ', ERROR_MESSAGE());
    END
END CATCH;
PRINT '';

-- ============================================================================
-- T07: TRIGGER APPEND-ONLY (UPDATE → marca old valid_to + crea new vigente)
-- Usa los niveles SEED (GUIDs fijos conocidos)
-- Verifica que: registro viejo tiene valid_to NOT NULL + registro nuevo con valid_to NULL
-- Usa ROLLBACK al final para no modificar datos SEED permanentemente
-- ============================================================================
PRINT '--- T07: Trigger append-only (UPDATE genera versión nueva + cierra vieja) ---';

SET @tests_total += 1;

-- Verificar que el nivel SEED Páver existe antes del test
IF NOT EXISTS (
    SELECT 1 FROM master.minimum_stock_levels
    WHERE level_id = '55555555-5555-5555-5555-555555555555'
      AND valid_to IS NULL
)
BEGIN
    SET @tests_skip += 1;
    PRINT '  [SKIP] T07: Nivel demo Páver (55555555-...) no encontrado con valid_to IS NULL. Ejecutar V004 SEED primero.';
END
ELSE
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION;

        -- Intentar UPDATE del nivel vigente (min=2 → min=3)
        UPDATE master.minimum_stock_levels
        SET
            min_qty        = 3.0000,
            max_qty        = 12.0000,
            reorder_qty    = 6.0000,
            set_by_user_id = '44444444-4444-4444-4444-444444444444',
            rationale      = N'SMOKE-T07: Test append-only trigger — actualización min=3, max=12.'
        WHERE level_id = '55555555-5555-5555-5555-555555555555';

        -- Verificar que el registro viejo fue cerrado (valid_to NOT NULL)
        DECLARE @old_closed BIT = 0;
        IF EXISTS (
            SELECT 1 FROM master.minimum_stock_levels
            WHERE level_id    = '55555555-5555-5555-5555-555555555555'
              AND valid_to    IS NOT NULL
              AND superseded_by IS NOT NULL
        )
            SET @old_closed = 1;

        -- Verificar que existe un registro nuevo vigente con item_id+company_id Páver y min_qty=3
        DECLARE @new_vigente BIT = 0;
        IF EXISTS (
            SELECT 1 FROM master.minimum_stock_levels
            WHERE item_id    = '33333333-3333-3333-3333-333333333333'
              AND company_id = '11111111-1111-1111-1111-111111111111'
              AND valid_to   IS NULL
              AND min_qty    = 3.0000
              AND max_qty    = 12.0000
              AND level_id  != '55555555-5555-5555-5555-555555555555'  -- distinto del original
        )
            SET @new_vigente = 1;

        IF @old_closed = 1 AND @new_vigente = 1
        BEGIN
            SET @tests_pass += 1;
            PRINT '  [PASS] T07: Trigger append-only correcto — viejo cerrado (valid_to NOT NULL) + nuevo vigente (valid_to NULL, min=3).';
        END
        ELSE
        BEGIN
            SET @tests_fail += 1;
            PRINT CONCAT('  [FAIL] T07: old_closed=', CAST(@old_closed AS NVARCHAR(1)),
                         ' new_vigente=', CAST(@new_vigente AS NVARCHAR(1)),
                         ' — esperados ambos = 1.');
        END

        ROLLBACK TRANSACTION;  -- Restaurar datos SEED originales
        PRINT '  [INFO] T07: Transacción revertida — datos SEED restaurados.';

    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        SET @tests_fail += 1;
        PRINT CONCAT('  [FAIL] T07: Excepción durante UPDATE: ', ERROR_MESSAGE());
    END CATCH;
END
PRINT '';

-- ============================================================================
-- T08: TRIGGER APPEND-ONLY RECHAZA EDICIÓN DE HISTÓRICO
-- Primero cerramos manualmente un registro (simulando histórico),
-- luego intentamos UPDATE sobre él → debe ser rechazado.
-- Usa ROLLBACK al final para no dejar datos sucios.
-- ============================================================================
PRINT '--- T08: Trigger append-only rechaza UPDATE sobre registro histórico ---';

SET @tests_total += 1;
BEGIN TRY
    BEGIN TRANSACTION;

    -- Crear un nivel demo nuevo con valid_to ya cerrado (simulando histórico)
    DECLARE @hist_level_id  UNIQUEIDENTIFIER = NEWID();
    DECLARE @hist_item_id   UNIQUEIDENTIFIER = NEWID();
    DECLARE @hist_company   UNIQUEIDENTIFIER = NEWID();
    DECLARE @hist_user      UNIQUEIDENTIFIER = NEWID();

    -- INSERT directo con valid_to NOT NULL (histórico)
    -- Necesitamos deshabilitar temporalmente el trigger append-only para este INSERT
    -- No es posible directamente; en cambio insertamos un vigente y luego lo cerramos
    -- con UPDATE SET valid_to manualmente (sin pasar por el trigger INSTEAD OF UPDATE
    -- que solo intercepta UPDATE, no INSERT).

    -- Paso 1: INSERT vigente
    INSERT INTO master.minimum_stock_levels (
        level_id, item_id, company_id, min_qty, max_qty,
        set_by_user_id, valid_from, valid_to, superseded_by
    )
    VALUES (
        @hist_level_id, @hist_item_id, @hist_company, 1.0000, 5.0000,
        @hist_user, DATEADD(DAY, -10, SYSUTCDATETIME()), NULL, NULL
    );

    -- Paso 2: Cerrar el nivel directamente (UPDATE que pasa por el INSTEAD OF trigger)
    -- El trigger va a crear un nuevo vigente y cerrar @hist_level_id.
    -- Para obtener un histórico "real", hacemos un UPDATE para activar el append-only:
    UPDATE master.minimum_stock_levels
    SET min_qty        = 2.0000,
        max_qty        = 6.0000,
        set_by_user_id = @hist_user,
        rationale      = N'SMOKE-T08: Segunda versión (crea historico del first)'
    WHERE level_id = @hist_level_id;
    -- Ahora @hist_level_id tiene valid_to NOT NULL (fue cerrado por el trigger)

    -- Verificar que @hist_level_id ahora es histórico
    IF NOT EXISTS (
        SELECT 1 FROM master.minimum_stock_levels
        WHERE level_id = @hist_level_id AND valid_to IS NOT NULL
    )
    BEGIN
        ROLLBACK TRANSACTION;
        SET @tests_skip += 1;
        PRINT '  [SKIP] T08: No se pudo preparar el histórico para el test. Verificar trigger append-only.';
    END
    ELSE
    BEGIN
        -- Paso 3: Intentar UPDATE sobre el histórico (debe ser bloqueado)
        DECLARE @blocked BIT = 0;
        BEGIN TRY
            UPDATE master.minimum_stock_levels
            SET min_qty = 99.0000
            WHERE level_id = @hist_level_id;
            -- Si llegamos aquí, NO fue bloqueado
        END TRY
        BEGIN CATCH
            SET @blocked = 1;
            PRINT CONCAT('  [INFO] T08: UPDATE bloqueado con mensaje: ', LEFT(ERROR_MESSAGE(), 150));
        END CATCH;

        IF @blocked = 1
        BEGIN
            SET @tests_pass += 1;
            PRINT '  [PASS] T08: Trigger append-only bloqueó correctamente el UPDATE sobre registro histórico.';
        END
        ELSE
        BEGIN
            SET @tests_fail += 1;
            PRINT '  [FAIL] T08: UPDATE sobre histórico NO fue bloqueado. Verificar lógica trigger tr_paveros_minmax_append_only.';
        END

        ROLLBACK TRANSACTION;
        PRINT '  [INFO] T08: Transacción revertida (sin datos sucios).';
    END

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    SET @tests_fail += 1;
    PRINT CONCAT('  [FAIL] T08: Excepción inesperada durante setup: ', ERROR_MESSAGE());
END CATCH;
PRINT '';

-- ============================================================================
-- RESUMEN FINAL
-- ============================================================================
PRINT '================================================================================';
PRINT '  PaverOS V004 SMOKE TEST — RESUMEN';
PRINT '================================================================================';
PRINT CONCAT('  Total tests:  ', @tests_total);
PRINT CONCAT('  PASS:         ', @tests_pass);
PRINT CONCAT('  FAIL:         ', @tests_fail);
PRINT CONCAT('  SKIP:         ', @tests_skip);
PRINT '';

IF @tests_fail = 0 AND @tests_skip = 0
BEGIN
    PRINT '  RESULTADO GLOBAL: PASS — V004 verificado completamente.';
    PRINT '  Proceder con Sprint 1.5 (Cross-empresa / inter_company_loans).';
END
ELSE IF @tests_fail = 0 AND @tests_skip > 0
BEGIN
    PRINT '  RESULTADO GLOBAL: PASS CON SKIPS — V004 estructura OK.';
    PRINT '  Revisar tests omitidos (SKIP) y ejecutar con datos SEED completos.';
END
ELSE
BEGIN
    PRINT '  RESULTADO GLOBAL: FAIL — Revisar tests fallidos antes de continuar.';
    PRINT '  Si el fallo es crítico: ejecutar V004 DOWN y corregir migración.';
END
PRINT '================================================================================';
GO

-- Mostrar datos SEED presentes como referencia visual final
PRINT '';
PRINT '--- Estado final master.minimum_stock_levels (datos demo) ---';
SELECT
    msl.level_id,
    msl.item_id,
    msl.company_id,
    msl.min_qty,
    msl.max_qty,
    msl.reorder_qty,
    msl.valid_from,
    msl.valid_to,
    CASE WHEN msl.valid_to IS NULL THEN 'VIGENTE' ELSE 'HISTORICO' END AS estado
FROM master.minimum_stock_levels msl
WHERE msl.rationale LIKE 'DEMO-V004%'
ORDER BY msl.company_id, msl.valid_from;
GO
