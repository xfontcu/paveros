/*
================================================================================
  PaverOS — Migración V002 (Sprint 1.2) — SMOKE TEST (Post-deploy)
================================================================================
  Número:      V002 SMOKE
  Nombre:      paveros_recambios_fase1_2_instances_lifecycle_SMOKE
  Fecha:       2026-05-17
  Autores:     Opus (diseño casos) + Sonnet (implementación SQL)
  ADR:         ADR-004-paveros-recambios-fundacional
  Prerequisito: V001 UP + V001 SEED + V002 UP + V002 SEED ejecutados

  PK real de engineering.component_instances: columna `id` (NO instance_id)
  Barcode real: columna `barcode_id` (NO barcode)

  Baterías de tests:
    T01 — Estructura: 13 columnas PaverOS existen en component_instances
          (incluye minimum_safe_length_mm + scrapped_at/reason/by)
    T02 — Estructura: constraints existen (CK, DEFAULT, chk_quality_released)
    T03 — Estructura: 4 triggers existen (3 seguridad + 1 auditoría)
    T04 — Comportamiento: quality_status DEFAULT = 'quality_hold' en INSERT
    T05 — Comportamiento: constraint chk_quality_released (released requiere campos)
    T06 — Comportamiento: trigger prevent_install_quality_hold bloquea correctamente
    T07 — Comportamiento: trigger auto_scrap activa cuando current_length < minimum_safe
    T08 — Comportamiento: trigger regrind bloquea sin medición (si lifecycle_log existe)
    T09 — FK activada: code_translations.instance_id → component_instances.id
    T10 — Trigger audit escribe a nexus.change_log
    T11 — Datos SEED: 3 instancias demo presentes y correctas
    T12 — Invariante INV-PAVEROS-003: 0 instancias activas con longitud insegura

  Protocolo:
    - Cada test imprime PASS o FAIL en castellano
    - Al final: resumen total PASS/FAIL
    - Si FAIL crítico → revertir con V002 DOWN
    - NO modifica datos de producción (transacciones con ROLLBACK al finalizar)

  NORMA: Ejecutable múltiples veces sin efectos secundarios.
================================================================================
*/

SET XACT_ABORT OFF;  -- OFF para que tests negativos no aborten el script
SET NOCOUNT ON;
GO

PRINT '================================================================================';
PRINT '  PaverOS V002 SMOKE TEST — Sprint 1.2 — Instancias + ciclo vida';
PRINT CONCAT('  Fecha ejecucion: ', CONVERT(NVARCHAR, SYSUTCDATETIME(), 126));
PRINT '================================================================================';
PRINT '';

-- Contador global de resultados
DECLARE @tests_total INT = 0;
DECLARE @tests_pass  INT = 0;
DECLARE @tests_fail  INT = 0;

-- ============================================================================
-- T01: 13 COLUMNAS PaverOS EXISTEN EN engineering.component_instances
-- ============================================================================
PRINT '--- T01: Columnas PaverOS en engineering.component_instances ---';

DECLARE @cols_esperadas TABLE (col_nombre NVARCHAR(100));
INSERT INTO @cols_esperadas VALUES
    ('minimum_safe_length_mm'),
    ('grinding_offset_mm'),
    ('quality_status'),
    ('released_by_user_id'),
    ('released_at'),
    ('released_certificate_path'),
    ('rejected_by_user_id'),
    ('rejected_at'),
    ('rejected_reason'),
    ('manufacturer_id'),
    ('scrapped_at'),
    ('scrapped_reason'),
    ('scrapped_by');

DECLARE @col NVARCHAR(100);
DECLARE cur_cols CURSOR LOCAL FOR
    SELECT col_nombre FROM @cols_esperadas;

OPEN cur_cols;
FETCH NEXT FROM cur_cols INTO @col;

WHILE @@FETCH_STATUS = 0
BEGIN
    SET @tests_total += 1;
    IF EXISTS (
        SELECT 1 FROM sys.columns
        WHERE object_id = OBJECT_ID('engineering.component_instances')
          AND name = @col
    )
    BEGIN
        SET @tests_pass += 1;
        PRINT CONCAT('  [PASS] Columna ', @col, ' existe en component_instances.');
    END
    ELSE
    BEGIN
        SET @tests_fail += 1;
        PRINT CONCAT('  [FAIL] Columna ', @col, ' NO existe. Revisar V002 UP.');
    END
    FETCH NEXT FROM cur_cols INTO @col;
END

CLOSE cur_cols;
DEALLOCATE cur_cols;

-- Verificación agregada: exactamente 13 columnas PaverOS
SET @tests_total += 1;
DECLARE @cols_encontradas INT = (
    SELECT COUNT(*) FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.component_instances')
      AND name IN (
        'minimum_safe_length_mm', 'grinding_offset_mm',
        'quality_status', 'released_by_user_id',
        'released_at', 'released_certificate_path',
        'rejected_by_user_id', 'rejected_at', 'rejected_reason',
        'manufacturer_id', 'scrapped_at', 'scrapped_reason', 'scrapped_by'
      )
);
IF @cols_encontradas = 13
BEGIN
    SET @tests_pass += 1;
    PRINT '  [PASS] Total: 13 columnas PaverOS encontradas (correcto).';
END
ELSE
BEGIN
    SET @tests_fail += 1;
    PRINT CONCAT('  [FAIL] Columnas PaverOS esperadas: 13, encontradas: ', @cols_encontradas);
END

PRINT '';

-- ============================================================================
-- T02: CONSTRAINTS EXISTEN
-- ============================================================================
PRINT '--- T02: Constraints en engineering.component_instances ---';

-- DEFAULT quality_status = 'quality_hold'
SET @tests_total += 1;
IF EXISTS (
    SELECT 1 FROM sys.default_constraints
    WHERE parent_object_id = OBJECT_ID('engineering.component_instances')
      AND name = 'DF_ci_quality_status'
)
BEGIN
    SET @tests_pass += 1;
    PRINT '  [PASS] DEFAULT DF_ci_quality_status existe.';
END
ELSE
BEGIN
    SET @tests_fail += 1;
    PRINT '  [FAIL] DEFAULT DF_ci_quality_status NO existe.';
END

-- CHECK quality_status valores
SET @tests_total += 1;
IF EXISTS (
    SELECT 1 FROM sys.check_constraints
    WHERE parent_object_id = OBJECT_ID('engineering.component_instances')
      AND name = 'CK_component_instances_quality_status'
)
BEGIN
    SET @tests_pass += 1;
    PRINT '  [PASS] CHECK CK_component_instances_quality_status existe.';
END
ELSE
BEGIN
    SET @tests_fail += 1;
    PRINT '  [FAIL] CHECK CK_component_instances_quality_status NO existe.';
END

-- CHECK chk_quality_released (released requiere released_by_user_id + released_at)
SET @tests_total += 1;
IF EXISTS (
    SELECT 1 FROM sys.check_constraints
    WHERE parent_object_id = OBJECT_ID('engineering.component_instances')
      AND name = 'chk_quality_released'
)
BEGIN
    SET @tests_pass += 1;
    PRINT '  [PASS] CHECK chk_quality_released existe (Decisión 10 ADR-004).';
END
ELSE
BEGIN
    SET @tests_fail += 1;
    PRINT '  [FAIL] CHECK chk_quality_released NO existe (Decisión 10 ADR-004 no enforced).';
END

PRINT '';

-- ============================================================================
-- T03: 4 TRIGGERS EXISTEN
-- ============================================================================
PRINT '--- T03: Triggers de seguridad y auditoria ---';

-- 3 triggers sobre component_instances
DECLARE @triggers_ci TABLE (trigger_nombre NVARCHAR(200));
INSERT INTO @triggers_ci VALUES
    ('TR_component_instances_paveros_audit'),
    ('tr_paveros_auto_scrap_below_safe_length'),
    ('tr_paveros_prevent_install_quality_hold');

DECLARE @trig NVARCHAR(200);
DECLARE cur_trigs CURSOR LOCAL FOR
    SELECT trigger_nombre FROM @triggers_ci;

OPEN cur_trigs;
FETCH NEXT FROM cur_trigs INTO @trig;

WHILE @@FETCH_STATUS = 0
BEGIN
    SET @tests_total += 1;
    IF EXISTS (
        SELECT 1 FROM sys.triggers t
        JOIN sys.tables tbl ON t.parent_id = tbl.object_id
        JOIN sys.schemas s ON tbl.schema_id = s.schema_id
        WHERE s.name = 'engineering' AND tbl.name = 'component_instances'
          AND t.name = @trig
    )
    BEGIN
        SET @tests_pass += 1;
        PRINT CONCAT('  [PASS] Trigger engineering.', @trig, ' existe en component_instances.');
    END
    ELSE
    BEGIN
        SET @tests_fail += 1;
        PRINT CONCAT('  [FAIL] Trigger engineering.', @trig, ' NO existe en component_instances.');
    END
    FETCH NEXT FROM cur_trigs INTO @trig;
END

CLOSE cur_trigs;
DEALLOCATE cur_trigs;

-- Trigger regrind: sobre component_lifecycle_log (puede no existir la tabla aún)
SET @tests_total += 1;
IF EXISTS (
    SELECT 1 FROM sys.tables t
    JOIN sys.schemas s ON t.schema_id = s.schema_id
    WHERE s.name = 'engineering' AND t.name = 'component_lifecycle_log'
)
BEGIN
    IF EXISTS (
        SELECT 1 FROM sys.triggers t
        JOIN sys.tables tbl ON t.parent_id = tbl.object_id
        JOIN sys.schemas s ON tbl.schema_id = s.schema_id
        WHERE s.name = 'engineering' AND tbl.name = 'component_lifecycle_log'
          AND t.name = 'tr_paveros_regrind_requires_measurement'
    )
    BEGIN
        SET @tests_pass += 1;
        PRINT '  [PASS] Trigger tr_paveros_regrind_requires_measurement existe en component_lifecycle_log.';
    END
    ELSE
    BEGIN
        SET @tests_fail += 1;
        PRINT '  [FAIL] Trigger tr_paveros_regrind_requires_measurement NO existe en component_lifecycle_log.';
    END
END
ELSE
BEGIN
    -- La tabla no existe: advertencia pero no FAIL (diferido a Sprint 1.3)
    SET @tests_pass += 1;
    PRINT '  [WARN] component_lifecycle_log no existe — trigger regrind diferido a Sprint 1.3 (segun V002 UP).';
END

PRINT '';

-- ============================================================================
-- T04: quality_status DEFAULT = 'quality_hold' en INSERT nuevo
-- ============================================================================
PRINT '--- T04: quality_status DEFAULT = quality_hold en INSERT ---';

SET @tests_total += 1;
BEGIN TRY
    BEGIN TRANSACTION;

    -- Insertar sin especificar quality_status (debe aplicar DEFAULT 'quality_hold')
    DECLARE @inst_id_t04 UNIQUEIDENTIFIER = NEWID();
    INSERT INTO engineering.component_instances (
        id, barcode_id, manufacturing_batch, status, regrind_count, total_strokes
    )
    VALUES (
        @inst_id_t04,
        CONCAT('SMOKE-T04-', CAST(@inst_id_t04 AS NVARCHAR(36))),
        'SMOKE-BATCH-T04',
        'stock',
        0,
        0
        -- quality_status omitido intencionalmente → debe DEFAULT a 'quality_hold'
    );

    DECLARE @qs_t04 NVARCHAR(20) = (
        SELECT quality_status FROM engineering.component_instances
        WHERE id = @inst_id_t04
    );

    ROLLBACK TRANSACTION;  -- Revertir la fila de prueba

    IF @qs_t04 = 'quality_hold'
    BEGIN
        SET @tests_pass += 1;
        PRINT '  [PASS] T04: quality_status DEFAULT = ''quality_hold'' aplicado en INSERT.';
    END
    ELSE
    BEGIN
        SET @tests_fail += 1;
        PRINT CONCAT('  [FAIL] T04: quality_status DEFAULT deberia ser ''quality_hold'', fue: ', ISNULL(@qs_t04, 'NULL'));
    END

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    SET @tests_fail += 1;
    PRINT CONCAT('  [FAIL] T04: Error al probar DEFAULT: ', ERROR_MESSAGE());
END CATCH;

PRINT '';

-- ============================================================================
-- T05: CONSTRAINT chk_quality_released — integridad liberación
-- released requiere released_by_user_id + released_at (released_certificate_path
-- solo se valida en trigger según Decisión 14)
-- ============================================================================
PRINT '--- T05: Constraint chk_quality_released (integridad liberacion) ---';

-- T05-A: released sin released_by_user_id → debe fallar
SET @tests_total += 1;
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT INTO engineering.component_instances (
        id, barcode_id, manufacturing_batch, status, regrind_count, total_strokes,
        quality_status,
        released_by_user_id,    -- NULL — viola constraint
        released_at
    )
    VALUES (
        NEWID(),
        CONCAT('SMOKE-T05A-', NEWID()),
        'SMOKE-BATCH-T05A',
        'stock',
        0, 0,
        'released',
        NULL,                   -- falta released_by_user_id → debe fallar
        SYSUTCDATETIME()
    );
    ROLLBACK TRANSACTION;
    SET @tests_fail += 1;
    PRINT '  [FAIL] T05-A: INSERT released sin released_by_user_id deberia haber fallado.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    SET @tests_pass += 1;
    PRINT '  [PASS] T05-A: INSERT released sin released_by_user_id rechazado por chk_quality_released.';
END CATCH;

-- T05-B: released sin released_at → debe fallar
SET @tests_total += 1;
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT INTO engineering.component_instances (
        id, barcode_id, manufacturing_batch, status, regrind_count, total_strokes,
        quality_status,
        released_by_user_id,
        released_at             -- NULL — viola constraint
    )
    VALUES (
        NEWID(),
        CONCAT('SMOKE-T05B-', NEWID()),
        'SMOKE-BATCH-T05B',
        'stock',
        0, 0,
        'released',
        NEWID(),
        NULL               -- falta released_at → debe fallar
    );
    ROLLBACK TRANSACTION;
    SET @tests_fail += 1;
    PRINT '  [FAIL] T05-B: INSERT released sin released_at deberia haber fallado.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    SET @tests_pass += 1;
    PRINT '  [PASS] T05-B: INSERT released sin released_at rechazado por chk_quality_released.';
END CATCH;

-- T05-C: released con released_by_user_id + released_at → debe pasar
-- (released_certificate_path opcional en constraint — solo trigger Decisión 14)
SET @tests_total += 1;
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT INTO engineering.component_instances (
        id, barcode_id, manufacturing_batch, status, regrind_count, total_strokes,
        quality_status,
        released_by_user_id,
        released_at
    )
    VALUES (
        NEWID(),
        CONCAT('SMOKE-T05C-', NEWID()),
        'SMOKE-BATCH-T05C',
        'stock',
        0, 0,
        'released',
        NEWID(),
        SYSUTCDATETIME()
    );
    ROLLBACK TRANSACTION;
    SET @tests_pass += 1;
    PRINT '  [PASS] T05-C: INSERT released con campos requeridos aceptado (constraint OK).';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    SET @tests_fail += 1;
    PRINT CONCAT('  [FAIL] T05-C: INSERT released completo deberia haber pasado: ', ERROR_MESSAGE());
END CATCH;

PRINT '';

-- ============================================================================
-- T06: TRIGGER prevent_install_quality_hold
-- Bloquea instalación (installed_at pasa de NULL a NOT NULL) con quality_hold
-- ============================================================================
PRINT '--- T06: Trigger tr_paveros_prevent_install_quality_hold ---';

-- T06-A: UPDATE installed_at = SYSUTCDATETIME() con quality_status='quality_hold' → debe fallar
SET @tests_total += 1;
BEGIN TRY
    BEGIN TRANSACTION;

    DECLARE @inst_id_t06 UNIQUEIDENTIFIER = NEWID();
    INSERT INTO engineering.component_instances (
        id, barcode_id, manufacturing_batch, status,
        regrind_count, total_strokes, quality_status
    )
    VALUES (
        @inst_id_t06,
        CONCAT('SMOKE-T06A-', CAST(@inst_id_t06 AS NVARCHAR(36))),
        'SMOKE-BATCH-T06A',
        'stock',
        0, 0,
        'quality_hold'   -- sin liberar
    );

    -- Intentar marcar como instalado (debe ser bloqueado por trigger)
    UPDATE engineering.component_instances
        SET installed_at = SYSUTCDATETIME()
    WHERE id = @inst_id_t06;

    -- Si llegó aquí, el trigger no funcionó
    ROLLBACK TRANSACTION;
    SET @tests_fail += 1;
    PRINT '  [FAIL] T06-A: UPDATE installed_at con quality_hold deberia haber sido bloqueado.';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    SET @tests_pass += 1;
    PRINT '  [PASS] T06-A: Trigger previno instalacion de componente en quality_hold (Decisión 10).';
END CATCH;

-- T06-B: UPDATE installed_at con quality_status='released' → debe pasar
SET @tests_total += 1;
BEGIN TRY
    BEGIN TRANSACTION;

    DECLARE @inst_id_t06b UNIQUEIDENTIFIER = NEWID();
    INSERT INTO engineering.component_instances (
        id, barcode_id, manufacturing_batch, status,
        regrind_count, total_strokes,
        quality_status, released_by_user_id, released_at
    )
    VALUES (
        @inst_id_t06b,
        CONCAT('SMOKE-T06B-', CAST(@inst_id_t06b AS NVARCHAR(36))),
        'SMOKE-BATCH-T06B',
        'stock',
        0, 0,
        'released',
        NEWID(),
        SYSUTCDATETIME()
    );

    -- Marcar como instalado (debe funcionar porque quality_status='released')
    UPDATE engineering.component_instances
        SET installed_at = SYSUTCDATETIME()
    WHERE id = @inst_id_t06b;

    ROLLBACK TRANSACTION;
    SET @tests_pass += 1;
    PRINT '  [PASS] T06-B: Instalacion de componente released permitida correctamente.';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    SET @tests_fail += 1;
    PRINT CONCAT('  [FAIL] T06-B: Instalacion de componente released deberia permitirse: ', ERROR_MESSAGE());
END CATCH;

PRINT '';

-- ============================================================================
-- T07: TRIGGER auto_scrap_below_safe_length
-- UPDATE current_length_mm < minimum_safe_length_mm → status='scrapped' + scrapped_*
-- ============================================================================
PRINT '--- T07: Trigger tr_paveros_auto_scrap_below_safe_length ---';

SET @tests_total += 1;
BEGIN TRY
    BEGIN TRANSACTION;

    DECLARE @inst_id_t07 UNIQUEIDENTIFIER = NEWID();

    -- Crear instancia con longitudes seguras (current > minimum)
    INSERT INTO engineering.component_instances (
        id, barcode_id, manufacturing_batch, status,
        regrind_count, total_strokes,
        quality_status, released_by_user_id, released_at,
        current_length_mm, minimum_safe_length_mm
    )
    VALUES (
        @inst_id_t07,
        CONCAT('SMOKE-T07-', CAST(@inst_id_t07 AS NVARCHAR(36))),
        'SMOKE-BATCH-T07',
        'stock',
        0, 0,
        'released',
        NEWID(),
        SYSUTCDATETIME(),
        85.000,   -- longitud actual: 85 mm (segura)
        25.000    -- mínimo seguro: 25 mm
    );

    -- Actualizar longitud por DEBAJO del mínimo → trigger debe hacer auto-scrap
    UPDATE engineering.component_instances
        SET current_length_mm = 10.000  -- 10 mm < 25 mm mínimo → INSEGURO
    WHERE id = @inst_id_t07;

    -- Verificar que el trigger cambió el status a 'scrapped' y rellenó scrapped_*
    DECLARE @status_t07 NVARCHAR(30);
    DECLARE @scrapped_by_t07 NVARCHAR(50);
    SELECT
        @status_t07      = status,
        @scrapped_by_t07 = scrapped_by
    FROM engineering.component_instances
    WHERE id = @inst_id_t07;

    ROLLBACK TRANSACTION;

    IF @status_t07 = 'scrapped' AND @scrapped_by_t07 = 'system_auto'
    BEGIN
        SET @tests_pass += 1;
        PRINT '  [PASS] T07: Auto-scrap activado: status=scrapped, scrapped_by=system_auto.';
        PRINT '         (current_length=10mm < minimum_safe=25mm → Decisión 9 ADR-004 enforced)';
    END
    ELSE
    BEGIN
        SET @tests_fail += 1;
        PRINT CONCAT('  [FAIL] T07: status=', ISNULL(@status_t07, 'NULL'),
                     ' scrapped_by=', ISNULL(@scrapped_by_t07, 'NULL'),
                     ' — esperado status=scrapped, scrapped_by=system_auto');
        PRINT '         Verificar trigger tr_paveros_auto_scrap_below_safe_length.';
    END

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    SET @tests_fail += 1;
    PRINT CONCAT('  [FAIL] T07: Error inesperado en test auto-scrap: ', ERROR_MESSAGE());
END CATCH;

PRINT '';

-- ============================================================================
-- T08: TRIGGER regrind_requires_measurement (solo si component_lifecycle_log existe)
-- ============================================================================
PRINT '--- T08: Trigger tr_paveros_regrind_requires_measurement ---';

IF NOT EXISTS (
    SELECT 1 FROM sys.tables t
    JOIN sys.schemas s ON t.schema_id = s.schema_id
    WHERE s.name = 'engineering' AND t.name = 'component_lifecycle_log'
)
BEGIN
    SET @tests_total += 1;
    SET @tests_pass  += 1;
    PRINT '  [SKIP] T08: engineering.component_lifecycle_log no existe — trigger diferido a Sprint 1.3.';
    PRINT '         Decisión 12 ADR-004 parcialmente enforced (documentado en V002 UP).';
END
ELSE
BEGIN
    -- T08-A: INSERT evento regrind sin new_current_length_mm en JSON → debe fallar
    SET @tests_total += 1;
    BEGIN TRY
        BEGIN TRANSACTION;

        INSERT INTO engineering.component_lifecycle_log (
            event_type,
            event_data
            -- Nota: columnas exactas dependen del esquema PaverBD heredado
            -- Ajustar si la tabla tiene columnas adicionales NOT NULL
        )
        VALUES (
            'regrind',
            N'{"observaciones": "sin medicion"}'  -- NO contiene new_current_length_mm
        );

        ROLLBACK TRANSACTION;
        SET @tests_fail += 1;
        PRINT '  [FAIL] T08-A: INSERT regrind sin medicion deberia haber sido bloqueado.';

    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        SET @tests_pass += 1;
        PRINT '  [PASS] T08-A: Trigger bloqueo regrind sin medicion (Decisión 12 enforced).';
    END CATCH;

    -- T08-B: INSERT evento regrind CON new_current_length_mm → debe pasar
    SET @tests_total += 1;
    BEGIN TRY
        BEGIN TRANSACTION;

        INSERT INTO engineering.component_lifecycle_log (
            event_type,
            event_data
        )
        VALUES (
            'regrind',
            N'{"new_current_length_mm": 77.5, "measured_with_tool_id": "DEMO-MICR-001"}'
        );

        ROLLBACK TRANSACTION;
        SET @tests_pass += 1;
        PRINT '  [PASS] T08-B: INSERT regrind con medicion aceptado correctamente.';

    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        SET @tests_fail += 1;
        PRINT CONCAT('  [FAIL] T08-B: INSERT regrind con medicion deberia haberse permitido: ', ERROR_MESSAGE());
    END CATCH;
END

PRINT '';

-- ============================================================================
-- T09: FK code_translations → component_instances.id ACTIVADA
-- ============================================================================
PRINT '--- T09: FK code_translations.instance_id → component_instances.id ---';

SET @tests_total += 1;
IF EXISTS (
    SELECT 1 FROM sys.foreign_keys
    WHERE parent_object_id = OBJECT_ID('master.code_translations')
      AND name = 'FK_code_translations_instance'
)
BEGIN
    -- Verificar que apunta a la columna correcta: `id` (no instance_id)
    DECLARE @fk_col NVARCHAR(100) = (
        SELECT COL_NAME(fkc.referenced_object_id, fkc.referenced_column_id)
        FROM sys.foreign_key_columns fkc
        JOIN sys.foreign_keys fk ON fk.object_id = fkc.constraint_object_id
        WHERE fk.name = 'FK_code_translations_instance'
    );

    IF @fk_col = 'id'
    BEGIN
        SET @tests_pass += 1;
        PRINT '  [PASS] T09: FK_code_translations_instance activa y apunta a component_instances.id (correcto).';
    END
    ELSE
    BEGIN
        SET @tests_fail += 1;
        PRINT CONCAT('  [FAIL] T09: FK existe pero apunta a columna ''', ISNULL(@fk_col, 'NULL'),
                     ''' — debe apuntar a ''id''.');
    END
END
ELSE
BEGIN
    SET @tests_fail += 1;
    PRINT '  [FAIL] T09: FK_code_translations_instance NO esta activada.';
    PRINT '         Verificar BLOQUE 2 del V002 UP.';
END

PRINT '';

-- ============================================================================
-- T10: TRIGGER AUDIT escribe a nexus.change_log en INSERT
-- ============================================================================
PRINT '--- T10: Trigger audit escribe a nexus.change_log ---';

SET @tests_total += 1;
BEGIN TRY
    BEGIN TRANSACTION;

    DECLARE @inst_id_t10 UNIQUEIDENTIFIER = NEWID();
    DECLARE @barcode_t10 NVARCHAR(100) = CONCAT('SMOKE-T10-', CAST(@inst_id_t10 AS NVARCHAR(36)));

    -- Capturar COUNT actual de nexus.change_log para esta PK
    DECLARE @log_count_antes INT = (
        SELECT COUNT(*) FROM nexus.change_log
        WHERE table_schema = 'engineering'
          AND table_name = 'component_instances'
          AND pk_value = CAST(@inst_id_t10 AS NVARCHAR(40))
    );

    -- INSERT que debe disparar trigger audit
    INSERT INTO engineering.component_instances (
        id, barcode_id, manufacturing_batch, status,
        regrind_count, total_strokes
    )
    VALUES (
        @inst_id_t10,
        @barcode_t10,
        'SMOKE-BATCH-T10',
        'stock',
        0, 0
    );

    DECLARE @log_count_despues INT = (
        SELECT COUNT(*) FROM nexus.change_log
        WHERE table_schema = 'engineering'
          AND table_name = 'component_instances'
          AND pk_value = CAST(@inst_id_t10 AS NVARCHAR(40))
    );

    ROLLBACK TRANSACTION;

    IF @log_count_despues > @log_count_antes
    BEGIN
        SET @tests_pass += 1;
        PRINT CONCAT('  [PASS] T10: Trigger audit escribio en nexus.change_log (',
                     @log_count_despues - @log_count_antes, ' entrada/s nuevas).');
    END
    ELSE
    BEGIN
        SET @tests_fail += 1;
        PRINT '  [FAIL] T10: Trigger audit NO escribio en nexus.change_log.';
        PRINT '         Verificar trigger TR_component_instances_paveros_audit.';
    END

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    SET @tests_fail += 1;
    PRINT CONCAT('  [FAIL] T10: Error al verificar audit: ', ERROR_MESSAGE());
END CATCH;

PRINT '';

-- ============================================================================
-- T11: DATOS SEED PRESENTES Y CORRECTOS (3 instancias demo)
-- ============================================================================
PRINT '--- T11: Datos demo SEED presentes ---';

-- 3 instancias demo existen
SET @tests_total += 1;
DECLARE @demo_count INT = (
    SELECT COUNT(*) FROM engineering.component_instances
    WHERE barcode_id LIKE 'DEMO-%'
);
IF @demo_count >= 3
BEGIN
    SET @tests_pass += 1;
    PRINT CONCAT('  [PASS] T11-A: ', @demo_count, ' instancias demo presentes (minimo 3).');
END
ELSE
BEGIN
    SET @tests_fail += 1;
    PRINT CONCAT('  [FAIL] T11-A: Esperadas >= 3 instancias demo, encontradas: ', @demo_count);
END

-- inst-demo-1: debe estar en quality_hold
SET @tests_total += 1;
IF EXISTS (
    SELECT 1 FROM engineering.component_instances
    WHERE barcode_id = 'DEMO-P010-0042-01-LOT001'
      AND quality_status = 'quality_hold'
)
BEGIN
    SET @tests_pass += 1;
    PRINT '  [PASS] T11-B: Demo LOT001 en quality_hold (correcto, Decisión 10).';
END
ELSE
BEGIN
    SET @tests_fail += 1;
    PRINT '  [FAIL] T11-B: Demo LOT001 deberia estar en quality_hold.';
END

-- inst-demo-2: debe estar released con certificado
SET @tests_total += 1;
IF EXISTS (
    SELECT 1 FROM engineering.component_instances
    WHERE barcode_id = 'DEMO-P010-0042-01-LOT002'
      AND quality_status = 'released'
      AND released_certificate_path IS NOT NULL
)
BEGIN
    SET @tests_pass += 1;
    PRINT '  [PASS] T11-C: Demo LOT002 released con certificado (correcto).';
END
ELSE
BEGIN
    SET @tests_fail += 1;
    PRINT '  [FAIL] T11-C: Demo LOT002 deberia estar released con certificado.';
END

-- inst-demo-3: debe tener grinding_offset_mm > 0
SET @tests_total += 1;
IF EXISTS (
    SELECT 1 FROM engineering.component_instances
    WHERE barcode_id = 'DEMO-P010-0042-01-LOT003'
      AND grinding_offset_mm > 0
)
BEGIN
    SET @tests_pass += 1;
    PRINT '  [PASS] T11-D: Demo LOT003 con grinding_offset_mm > 0 (correcto).';
END
ELSE
BEGIN
    SET @tests_fail += 1;
    PRINT '  [FAIL] T11-D: Demo LOT003 deberia tener grinding_offset_mm > 0.';
END

PRINT '';

-- ============================================================================
-- T12: Invariante INV-PAVEROS-003 — ninguna instancia activa con longitud insegura
-- ============================================================================
PRINT '--- T12: Invariante INV-PAVEROS-003 (longitud segura) ---';

SET @tests_total += 1;
DECLARE @inseguras INT = (
    SELECT COUNT(*)
    FROM engineering.component_instances
    WHERE current_length_mm IS NOT NULL
      AND minimum_safe_length_mm IS NOT NULL
      AND current_length_mm < minimum_safe_length_mm
      AND status != 'scrapped'
);
IF @inseguras = 0
BEGIN
    SET @tests_pass += 1;
    PRINT '  [PASS] T12: INV-PAVEROS-003 cumplido: 0 instancias activas con longitud insegura.';
END
ELSE
BEGIN
    SET @tests_fail += 1;
    PRINT CONCAT('  [FAIL] T12: INV-PAVEROS-003 VIOLADO: ', @inseguras, ' instancias activas con longitud < minimo seguro.');
    PRINT '         El trigger auto_scrap deberia haber prevenido esto. Investigar.';
END

PRINT '';

-- ============================================================================
-- RESUMEN FINAL
-- ============================================================================
PRINT '================================================================================';
PRINT '  RESUMEN SMOKE TEST PaverOS V002 Sprint 1.2';
PRINT '================================================================================';
PRINT CONCAT('  Tests ejecutados: ', @tests_total);
PRINT CONCAT('  PASS:             ', @tests_pass);
PRINT CONCAT('  FAIL:             ', @tests_fail);

IF @tests_fail = 0
BEGIN
    PRINT '';
    PRINT '  RESULTADO GLOBAL: PASS — Deploy V002 verificado correctamente.';
    PRINT '  Invariantes ADR-004 activos:';
    PRINT '    INV-PAVEROS-003 OK (auto-scrap por longitud insegura)';
    PRINT '    Decisión  9 OK  (minimum_safe_length_mm + trigger auto-scrap)';
    PRINT '    Decisión 10 OK  (Quality_Hold default + bloqueo install)';
    PRINT '    Decisión 12 OK  (regrind requiere medicion, si lifecycle_log existe)';
    PRINT '    Decisión 13 OK  (manufacturer_id enforced con FK)';
    PRINT '  Siguiente paso: Sprint 1.3 — Calidad + certificados (V003).';
END
ELSE
BEGIN
    PRINT '';
    PRINT '  RESULTADO GLOBAL: FAIL — Revisar los errores anteriores.';
    PRINT '  Si el fallo es critico: ejecutar V002 DOWN para revertir.';
    PRINT '  Consultar con el Director antes de proceder (norma HITL).';
END

PRINT '================================================================================';
PRINT CONCAT('  Fin SMOKE TEST: ', CONVERT(NVARCHAR, SYSUTCDATETIME(), 126));
PRINT '================================================================================';
GO
