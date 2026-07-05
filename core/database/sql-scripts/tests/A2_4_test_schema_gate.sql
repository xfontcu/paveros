-- ============================================================================
-- A2_4_test_schema_gate.sql — SEMANA 2 / EQUIPO A / A2.4
-- Test de sync.sp_validate_schema_version_compatibility en PaverBD_STAGING
-- Ejecutar: sqlcmd -S <srv> -E -d PaverBD_STAGING -I -b -i A2_4_test_schema_gate.sql
-- Prerrequisito: A2_0_setup_deptos.sql
--
-- NOTA DE DISENO (mapping con el plan de Semana 2): el versionado por depto
-- NO usa una tabla nueva 'sync.schema_version_depto'; el diseno aprobado en
-- Semana 1 lo integra en sync.sync_state.reported_schema_version (una fila
-- por depto, 3NF, misma funcion). La version central es MAX(id) de
-- dome_core.schema_version (IDENTITY monotono de migraciones).
--
-- COBERTURA (umbral MAX_GAP = 50, boundary testing):
--   T1  gap = 0   => @compatible = 1 (SYNC_GATE_PASS)
--   T2  gap = 50  => @compatible = 1 (frontera inclusiva)
--   T3  gap = 51  => @compatible = 0 (SYNC_GATE_REJECT)
--   T4  gap negativo (depto por detras de central) => ABS() aplica igual
--   T5  version desconocida (sin @target_version ni reporte previo)
--       => @compatible = 0 fail-closed (DEPTO_VERSION_UNKNOWN)
--   T6  persistencia: re-validacion con NULL usa la ultima version reportada
--   T7  depto no registrado => THROW 51041
--   T8  eventos SYNC_GATE_PASS / SYNC_GATE_REJECT en audit.audit_ledger
-- ============================================================================
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
GO

DECLARE @run_start DATETIME2(7) = SYSUTCDATETIME();

DECLARE @V INT = (SELECT MAX(id) FROM dome_core.schema_version);
IF @V IS NULL THROW 60400, N'A2.4: dome_core.schema_version vacia.', 1;
PRINT CONCAT('Version central actual (MAX id): ', @V);

DECLARE @compatible BIT, @central INT, @depto INT, @gap INT, @rc INT;

-- ------------------------------------------------------------- T1: gap = 0
EXEC @rc = sync.sp_validate_schema_version_compatibility
     @source_depto_id = 4, @target_version = @V,
     @compatible = @compatible OUTPUT, @central_version = @central OUTPUT,
     @depto_version = @depto OUTPUT, @version_gap = @gap OUTPUT;
IF @rc <> 0 OR @compatible <> 1 OR @central <> @V OR @depto <> @V OR @gap <> 0
    THROW 60410, N'T1: gap=0 debia ser compatible=1.', 1;
PRINT 'PASS T1: gap 0 => compatible=1';

-- ------------------------------------------------- T2: gap = 50 (frontera)
DECLARE @v50 INT = @V + 50;
EXEC @rc = sync.sp_validate_schema_version_compatibility
     @source_depto_id = 5, @target_version = @v50,
     @compatible = @compatible OUTPUT, @central_version = @central OUTPUT,
     @depto_version = @depto OUTPUT, @version_gap = @gap OUTPUT;
IF @rc <> 0 OR @compatible <> 1 OR @gap <> 50
    THROW 60420, N'T2: gap=50 (frontera inclusiva) debia ser compatible=1.', 1;
PRINT 'PASS T2: gap 50 => compatible=1 (frontera inclusiva)';

-- ---------------------------------------------------- T3: gap = 51 (REJECT)
DECLARE @v51 INT = @V + 51;
EXEC @rc = sync.sp_validate_schema_version_compatibility
     @source_depto_id = 6, @target_version = @v51,
     @compatible = @compatible OUTPUT, @central_version = @central OUTPUT,
     @depto_version = @depto OUTPUT, @version_gap = @gap OUTPUT;
IF @rc <> 0 OR @compatible <> 0 OR @gap <> 51
    THROW 60430, N'T3: gap=51 debia ser compatible=0.', 1;
PRINT 'PASS T3: gap 51 => compatible=0 (REJECT)';

-- ------------------------------- T4: depto por detras de central (ABS gap)
DECLARE @vback INT = CASE WHEN @V - 10 >= 1 THEN @V - 10 ELSE 1 END;
EXEC @rc = sync.sp_validate_schema_version_compatibility
     @source_depto_id = 9, @target_version = @vback,
     @compatible = @compatible OUTPUT, @central_version = @central OUTPUT,
     @depto_version = @depto OUTPUT, @version_gap = @gap OUTPUT;
IF @rc <> 0 OR @compatible <> 1 OR @gap <> ABS(@V - @vback)
    THROW 60440, N'T4: gap negativo (ABS) mal calculado.', 1;
PRINT 'PASS T4: depto por detras de central => ABS(gap) correcto, compatible=1';

-- -------------------- T5: version desconocida => fail-closed (compatible=0)
EXEC @rc = sync.sp_validate_schema_version_compatibility
     @source_depto_id = 10, @target_version = NULL,
     @compatible = @compatible OUTPUT, @central_version = @central OUTPUT,
     @depto_version = @depto OUTPUT, @version_gap = @gap OUTPUT;
IF @rc <> 0 OR @compatible <> 0 OR @depto IS NOT NULL OR @gap IS NOT NULL
    THROW 60450, N'T5: version desconocida debia cerrar el gate (fail-closed).', 1;
PRINT 'PASS T5: version desconocida => compatible=0 (fail-closed, DEPTO_VERSION_UNKNOWN)';

-- ------------------- T6: persistencia (re-validacion usa version reportada)
EXEC @rc = sync.sp_validate_schema_version_compatibility
     @source_depto_id = 4, @target_version = NULL,
     @compatible = @compatible OUTPUT, @central_version = @central OUTPUT,
     @depto_version = @depto OUTPUT, @version_gap = @gap OUTPUT;
IF @rc <> 0 OR @compatible <> 1 OR @depto <> @V OR @gap <> 0
    THROW 60460, N'T6: la re-validacion no reutilizo la version reportada en sync_state.', 1;
IF (SELECT reported_schema_version FROM sync.sync_state WHERE source_depto_id = 4) <> @V
   OR (SELECT last_validation_result FROM sync.sync_state WHERE source_depto_id = 4) <> 1
   OR (SELECT last_validation_result FROM sync.sync_state WHERE source_depto_id = 6) <> 0
    THROW 60461, N'T6: sync_state no persistio version/resultado de validacion.', 1;
PRINT 'PASS T6: persistencia en sync_state (reported_schema_version + last_validation_result)';

-- ------------------------------------- T7: depto no registrado => THROW 51041
DECLARE @err INT = 0;
BEGIN TRY
    EXEC sync.sp_validate_schema_version_compatibility
         @source_depto_id = 997, @target_version = 1,
         @compatible = @compatible OUTPUT, @central_version = @central OUTPUT,
         @depto_version = @depto OUTPUT, @version_gap = @gap OUTPUT;
END TRY
BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
IF @err <> 51041 THROW 60470, N'T7: depto no registrado debia lanzar 51041.', 1;
PRINT 'PASS T7: depto no registrado => THROW 51041 (fail-closed)';

-- --------------------------------------------- T8: eventos en audit_ledger
IF (SELECT COUNT(*) FROM audit.audit_ledger WHERE action = 'SYNC_GATE_PASS'   AND [timestamp] >= @run_start) < 4
    THROW 60480, N'T8: faltan eventos SYNC_GATE_PASS (T1,T2,T4,T6).', 1;
IF (SELECT COUNT(*) FROM audit.audit_ledger WHERE action = 'SYNC_GATE_REJECT' AND [timestamp] >= @run_start) < 2
    THROW 60481, N'T8: faltan eventos SYNC_GATE_REJECT (T3,T5).', 1;
IF EXISTS (SELECT 1 FROM audit.audit_ledger
           WHERE action = 'SYNC_GATE_REJECT' AND [timestamp] >= @run_start
             AND ISJSON(details) <> 1)
    THROW 60482, N'T8: details de eventos REJECT no es JSON valido.', 1;
PRINT 'PASS T8: audit_ledger con SYNC_GATE_PASS x4 + SYNC_GATE_REJECT x2 (details JSON)';

PRINT 'A2.4: TODOS LOS ASSERTS PASSED';
GO
