/*
================================================================================
  PaverOS - Migracion V382 - Invariante INV-059 Recovery Model Phase
================================================================================
  Numero:      V382
  Nombre:      invariant_recovery_model_phase
  Fecha:       2026-05-19
  Autores:     Opus (diseno) + Xavier Fontcuberta (Director, aprobacion plan 8 pasos)
  ADR:         ADR-007 (recovery model strategy)
  Hilo:        Sesion cierre hilos abiertos - bug log lleno desbloqueado

  Proposito:
    Crear invariante INV-059 que verifica coherencia entre:
      - dome_core.system_state.state_mode (IMPLEMENTACION / NORMAL / SIMULACION)
      - DATABASEPROPERTYEX('PaverBD', 'Recovery') (SIMPLE / FULL / BULK_LOGGED)
      - production.operator_machine_sessions (operarios reales)
      - msdb.dbo.backupset (ultimo backup log)

    Si trigger condition ADR-007 se cumple (mode=NORMAL + operarios reales),
    y BD sigue en SIMPLE -> violacion -> Director ve la alerta y ejecuta
    procedimiento ADR-007 seccion 7 (migracion a FULL + politica backups).

    Si BD esta en FULL y ultimo backup log > 30 min -> violacion (politica
    incumplida).

  Compatibilidad:
    Aditivo. Inserta UNA fila en dbo.business_invariants.
    Si el codigo INV-059 ya existe, se omite (idempotente).
================================================================================
*/

SET XACT_ABORT ON;
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

-- NOTA: NO usar 'USE <db>'. La BD se determina por la conexion.

BEGIN TRY
    BEGIN TRANSACTION;

    PRINT '==> V382 invariant_recovery_model_phase: inicio';

    ---------------------------------------------------------------------------
    -- 1. Validar dependencias
    ---------------------------------------------------------------------------
    IF OBJECT_ID('dbo.business_invariants') IS NULL
        RAISERROR('Tabla dbo.business_invariants no existe.', 16, 1);
    IF OBJECT_ID('dome_core.system_state') IS NULL
        RAISERROR('Tabla dome_core.system_state no existe.', 16, 1);
    IF OBJECT_ID('production.operator_machine_sessions') IS NULL
        RAISERROR('Tabla production.operator_machine_sessions no existe.', 16, 1);

    PRINT '   [OK] Dependencias verificadas';

    ---------------------------------------------------------------------------
    -- 2. Insertar invariante INV-059 (idempotente)
    ---------------------------------------------------------------------------
    IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-059')
    BEGIN
        INSERT INTO dbo.business_invariants
            (code, name, description, category, ers_section, biblia_reference,
             enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
        VALUES (
            'INV-059',
            'Recovery model coherente con fase del sistema (ADR-007)',
            'Verifica coherencia entre dome_core.system_state.state_mode, recovery_model de PaverBD, '
              + 'operarios reales con sesiones post 2026-05-19, y ultimo backup log. '
              + 'FAIL = sistema en estado inconsistente segun ADR-007. '
              + 'Trigger: mode=NORMAL + operarios_reales>=1 + recovery=SIMPLE -> migrar a FULL. '
              + 'O recovery=FULL + ultimo backup log > 30min -> politica backup incumplida.',
            'arquitectura',
            'ADR-007',
            'ADR-007-recovery-model-strategy.md',
            'verification_query (invariant_check_results worker, cada 24h)',
            -- Query devuelve 0 = PASS, >0 = FAIL
            'SELECT CASE '
              + 'WHEN current_recovery = ''SIMPLE'' AND current_mode = ''IMPLEMENTACION'' THEN 0 '
              + 'WHEN current_recovery = ''SIMPLE'' AND current_mode = ''SIMULACION'' THEN 0 '
              + 'WHEN current_recovery = ''SIMPLE'' AND current_mode = ''NORMAL'' AND operarios_reales = 0 THEN 0 '
              + 'WHEN current_recovery = ''SIMPLE'' AND current_mode = ''NORMAL'' AND operarios_reales >= 1 THEN 1 '
              + 'WHEN current_recovery = ''FULL'' AND last_log_backup IS NULL THEN 1 '
              + 'WHEN current_recovery = ''FULL'' AND DATEDIFF(MINUTE, last_log_backup, SYSDATETIME()) > 30 THEN 1 '
              + 'ELSE 0 END AS violations '
              + 'FROM ( '
              + '  SELECT '
              + '    CAST(DATABASEPROPERTYEX(''PaverBD'', ''Recovery'') AS VARCHAR(20)) AS current_recovery, '
              + '    (SELECT TOP 1 state_mode FROM dome_core.system_state WHERE is_active = 1) AS current_mode, '
              + '    (SELECT COUNT(DISTINCT operator_id) FROM production.operator_machine_sessions '
              + '       WHERE created_at > ''2026-05-19'') AS operarios_reales, '
              + '    (SELECT MAX(backup_finish_date) FROM msdb.dbo.backupset '
              + '       WHERE database_name = ''PaverBD'' AND type = ''L'') AS last_log_backup '
              + ') AS s',
            'high',
            1,
            SYSDATETIME()
        );

        PRINT '   [OK] INV-059 insertado en dbo.business_invariants';
    END
    ELSE
    BEGIN
        PRINT '   [SKIP] INV-059 ya existe (idempotencia)';
    END

    ---------------------------------------------------------------------------
    -- 3. Registrar V382 en migration_history
    ---------------------------------------------------------------------------
    IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE script_name LIKE 'V382_invariant_recovery%')
    BEGIN
        INSERT INTO dbo.migration_history
            (version, script_name, applied_by, applied_at, success, checksum)
        VALUES
            ('382',
             'V382_invariant_recovery_model_phase.sql',
             SYSTEM_USER,
             SYSDATETIME(),
             1,
             CONVERT(VARCHAR(64), HASHBYTES('SHA2_256', 'V382_invariant_recovery_model_phase_2026-05-19'), 2));
        PRINT '   [OK] Registrada en dbo.migration_history';
    END
    ELSE PRINT '   [SKIP] V382 ya registrada';

    ---------------------------------------------------------------------------
    -- 4. Smoke test: ejecutar la verification_query y mostrar resultado
    ---------------------------------------------------------------------------
    DECLARE @qry NVARCHAR(MAX);
    SELECT @qry = verification_query FROM dbo.business_invariants WHERE code = 'INV-059';

    DECLARE @result TABLE (violations INT);
    INSERT INTO @result EXEC sp_executesql @qry;

    DECLARE @v INT = (SELECT TOP 1 violations FROM @result);
    PRINT '';
    PRINT '   [SMOKE] verification_query ejecuta sin error. violations = ' + CAST(@v AS VARCHAR(10));

    IF @v = 0
        PRINT '   [PASS] INV-059 PASS (recovery model coherente con fase)';
    ELSE
        PRINT '   [FAIL] INV-059 FAIL - revisar ADR-007 seccion 7';

    COMMIT TRANSACTION;
    PRINT '';
    PRINT '==> V382 invariant_recovery_model_phase: COMPLETADA';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '';
    PRINT '==> V382 FALLIDA. Error: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO
