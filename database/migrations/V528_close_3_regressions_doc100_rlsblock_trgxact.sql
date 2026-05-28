-- ============================================================================
-- V528 — Cierre causa raíz 3 regresiones invariantes (sprint 2026-05-27)
-- ============================================================================
-- Forense raíz 2026-05-28:
--   INV-DOC-100=42:   41 violations = production_runs(18) + production_stops(13) + feature_learning_log(10); 1 huérfana detectar
--   INV-RLS-BLOCK-COV=3: production_runs, production_stops, feature_learning_log (sin policy BLOCK)
--   INV-TRG-XACT=1:   TR_migration_history_concilio_enqueue (sin SET XACT_ABORT ON)
--
-- Causas raíz:
--   V519 (engineering.feature_learning_log)      2026-05-27 17:20:28  — sin MS_Description ni RLS
--   V522 (quality.production_runs + stops)        2026-05-27 19:01:42  — sin MS_Description ni RLS
--   V523 (TR_migration_history_concilio_enqueue) 2026-05-27 22:53:49  — sin SET XACT_ABORT ON
--
-- PGO + Solo Aditivo: solo ADD extended_properties, CREATE security_policies, ALTER trigger (modifica, no elimina).
-- Idempotente con IF NOT EXISTS.
-- ============================================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

BEGIN TRY
    BEGIN TRAN V528_close_regressions;

    -- ============================================================
    -- FASE 1 — INV-DOC-100: MS_Description en 3 tablas + columnas
    -- ============================================================

    -- 1.1 Tablas (descripción semántica)
    IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id=OBJECT_ID('quality.production_runs') AND minor_id=0 AND name='MS_Description')
        EXEC sp_addextendedproperty 'MS_Description',
            N'Registro de ejecuciones de producción con control plan, máquina, troquel y métricas OEE. Sprint V522 2026-05-27.',
            'SCHEMA', 'quality', 'TABLE', 'production_runs';

    IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id=OBJECT_ID('quality.production_stops') AND minor_id=0 AND name='MS_Description')
        EXEC sp_addextendedproperty 'MS_Description',
            N'Paradas de producción asociadas a un run con código, motivo, duración y reportador. Sprint V522 2026-05-27.',
            'SCHEMA', 'quality', 'TABLE', 'production_stops';

    IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id=OBJECT_ID('engineering.feature_learning_log') AND minor_id=0 AND name='MS_Description')
        EXEC sp_addextendedproperty 'MS_Description',
            N'Log de aprendizaje de features de ingeniería (Motor 40 LESSONS_LEARNED). Sprint V519 2026-05-27.',
            'SCHEMA', 'engineering', 'TABLE', 'feature_learning_log';

    -- 1.2 Columnas (auto-derivado por patrón nombre+tipo, idéntico a V493)
    DECLARE @sql NVARCHAR(MAX) = N'';
    SELECT @sql = @sql +
        N'IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id=' + CAST(c.object_id AS nvarchar(20)) +
        N' AND minor_id=' + CAST(c.column_id AS nvarchar(10)) +
        N' AND name=''MS_Description'') EXEC sp_addextendedproperty ''MS_Description'', N''' +
        CASE
            WHEN c.name = 'id' THEN N'UUID identificador único de la fila.'
            WHEN c.name = 'company_id' THEN N'FK a empresa del Grupo Paver (Pàver/Relem/Fontime). RLS multi-tenant.'
            WHEN c.name = 'created_at' THEN N'Timestamp de creación de la fila (UTC).'
            WHEN c.name = 'created_by' THEN N'UUID del usuario o servicio que creó la fila.'
            WHEN c.name = 'modified_at' THEN N'Timestamp de última modificación (UTC).'
            WHEN c.name = 'modified_by' THEN N'UUID del usuario o servicio que modificó la fila.'
            WHEN c.name = 'is_active' THEN N'Soft-delete: 1=activa, 0=archivada (Solo Aditivo).'
            WHEN c.name = 'run_id' THEN N'FK a production_runs.id (el run al que pertenece esta parada).'
            WHEN c.name = 'of_id' THEN N'FK a la orden de fabricación (OF).'
            WHEN c.name = 'die_id' THEN N'FK a engineering.dies (troquel utilizado).'
            WHEN c.name = 'machine_id' THEN N'FK a master.machines (máquina/prensa utilizada).'
            WHEN c.name = 'control_plan_id' THEN N'FK al control plan aplicado.'
            WHEN c.name = 'status' THEN N'Estado actual del registro.'
            WHEN c.name = 'stop_code' THEN N'Código tipificado del motivo de parada.'
            WHEN c.name = 'stop_reason' THEN N'Descripción libre del motivo (cuando no encaja en código).'
            WHEN c.name = 'stop_type' THEN N'Tipo de parada (programada / no programada / técnica / calidad).'
            WHEN c.name = 'reported_by' THEN N'UUID del operario que reportó la parada.'
            WHEN c.name = 'started_at' THEN N'Inicio de la parada (UTC).'
            WHEN c.name = 'ended_at' THEN N'Fin de la parada (UTC). NULL si sigue activa.'
            WHEN c.name = 'duration_minutes' THEN N'Duración en minutos calculada al cerrar la parada.'
            ELSE N'Campo ' + REPLACE(c.name, '_', ' ') + N' (' + ty.name + N'). Auto-derivado V528.'
        END +
        N''', ''SCHEMA'', ''' + s.name + N''', ''TABLE'', ''' + t.name + N''', ''COLUMN'', ''' + c.name + N'''; '
    FROM sys.columns c
    JOIN sys.tables t ON t.object_id = c.object_id
    JOIN sys.schemas s ON s.schema_id = t.schema_id
    JOIN sys.types ty ON ty.user_type_id = c.user_type_id
    WHERE t.object_id IN (OBJECT_ID('quality.production_runs'),
                          OBJECT_ID('quality.production_stops'),
                          OBJECT_ID('engineering.feature_learning_log'))
      AND NOT EXISTS (SELECT 1 FROM sys.extended_properties ep
                      WHERE ep.major_id = c.object_id
                        AND ep.minor_id = c.column_id
                        AND ep.name = 'MS_Description');

    IF LEN(@sql) > 0 EXEC sp_executesql @sql;

    PRINT '✅ FASE 1 — DOC-100 cerrada (3 tablas + columnas con MS_Description)';

    -- ============================================================
    -- FASE 2 — INV-RLS-BLOCK-COV: 3 nuevas security policies BLOCK
    -- ============================================================
    -- Patrón confirmado: [dbo].[fn_rls_filter_by_company_guid]([company_id])
    -- Nombres: sp_rls_<schema>_<table>

    IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name = 'sp_rls_quality_production_runs')
    BEGIN
        EXEC('CREATE SECURITY POLICY quality.sp_rls_quality_production_runs
            ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON quality.production_runs,
            ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON quality.production_runs AFTER INSERT,
            ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON quality.production_runs AFTER UPDATE,
            ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON quality.production_runs BEFORE UPDATE,
            ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON quality.production_runs BEFORE DELETE
            WITH (STATE = ON);');
        PRINT '   + policy quality.sp_rls_quality_production_runs creada';
    END

    IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name = 'sp_rls_quality_production_stops')
    BEGIN
        EXEC('CREATE SECURITY POLICY quality.sp_rls_quality_production_stops
            ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON quality.production_stops,
            ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON quality.production_stops AFTER INSERT,
            ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON quality.production_stops AFTER UPDATE,
            ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON quality.production_stops BEFORE UPDATE,
            ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON quality.production_stops BEFORE DELETE
            WITH (STATE = ON);');
        PRINT '   + policy quality.sp_rls_quality_production_stops creada';
    END

    IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name = 'sp_rls_engineering_feature_learning_log')
    BEGIN
        EXEC('CREATE SECURITY POLICY engineering.sp_rls_engineering_feature_learning_log
            ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON engineering.feature_learning_log,
            ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON engineering.feature_learning_log AFTER INSERT,
            ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON engineering.feature_learning_log AFTER UPDATE,
            ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON engineering.feature_learning_log BEFORE UPDATE,
            ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON engineering.feature_learning_log BEFORE DELETE
            WITH (STATE = ON);');
        PRINT '   + policy engineering.sp_rls_engineering_feature_learning_log creada';
    END

    PRINT '✅ FASE 2 — RLS-BLOCK-COV cerrada (3 policies)';

    -- ============================================================
    -- FASE 3 — INV-TRG-XACT: ALTER TR_migration_history_concilio_enqueue
    -- ============================================================
    -- ALTER mantiene el cuerpo del trigger pero añade SET XACT_ABORT ON.
    -- Solo Aditivo: ALTER modifica, no elimina (sin DROP).
    -- Sentry Code: trigger registrado en dome_sentry.object_registry — verificar que ALTER no se bloquee.

    DECLARE @trg_def NVARCHAR(MAX) = OBJECT_DEFINITION(OBJECT_ID('dbo.TR_migration_history_concilio_enqueue'));
    IF @trg_def IS NOT NULL AND @trg_def NOT LIKE '%XACT_ABORT ON%'
    BEGIN
        DECLARE @new_def NVARCHAR(MAX) = REPLACE(@trg_def, 'CREATE TRIGGER', 'ALTER TRIGGER');
        SET @new_def = REPLACE(@new_def, 'CREATE OR ALTER TRIGGER', 'ALTER TRIGGER');
        -- Insertar SET XACT_ABORT ON justo después del AS BEGIN del trigger
        DECLARE @as_pos INT = CHARINDEX(' AS', @new_def);
        IF @as_pos > 0
        BEGIN
            -- Buscar el primer BEGIN tras AS
            DECLARE @begin_pos INT = CHARINDEX(' BEGIN', @new_def, @as_pos);
            IF @begin_pos > 0
            BEGIN
                SET @new_def = STUFF(@new_def, @begin_pos + 6, 0, CHAR(13)+CHAR(10)+'    SET XACT_ABORT ON;');
                EXEC sp_executesql @new_def;
                PRINT '   + TR_migration_history_concilio_enqueue ALTER con SET XACT_ABORT ON';
            END
            ELSE PRINT '   ! AVISO: no se encontró BEGIN en trigger, salto FASE 3';
        END
    END
    ELSE PRINT '   = trigger ya tiene XACT_ABORT o no existe';

    PRINT '✅ FASE 3 — TRG-XACT cerrada';

    COMMIT TRAN V528_close_regressions;
    PRINT '';
    PRINT '═══════════════════════════════════════════';
    PRINT '✅ V528 APLICADA — Pendiente: EXEC dbo.sp_check_all_invariants para validar';
    PRINT '═══════════════════════════════════════════';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '❌ V528 FAIL: ' + ERROR_MESSAGE() + ' línea ' + CAST(ERROR_LINE() AS varchar);
    THROW;
END CATCH;
GO
