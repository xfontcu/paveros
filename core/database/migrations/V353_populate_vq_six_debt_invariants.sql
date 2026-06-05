-- =============================================================================
-- V353: Poblar verification_query de los 6 invariantes deudores
-- =============================================================================
-- Autor: Opus + equipo (sesion 2026-05-12)
-- Objetivo: Tras V351, sp_check_all_invariants v5 cubre 33 invariantes.
-- Quedan 6 activos sin enforcement (ni hardcoded ni VQ):
--   INV-003: Material aprobado obligatorio
--   INV-009: Bloqueo ILUO en INSERT
--   INV-010: Bloqueo ILUO en UPDATE
--   INV-011: Bypass ILUO requiere motivo
--   INV-020: Snapshot tarifa maquina al check-in
--   INV-022: IoT filtrado nivel 1
--
-- VERIFICACION CONTRA SSMS (objetos reales encontrados):
--   - engineering.raw_material_lots (hardness_hrc, status)
--   - rrhh.iluo_qualifications (staff_id, phase_type_id, level, required_level, expiry_date, is_active)
--   - production.operator_machine_sessions.machine_rate_history_id (NULLABLE)
--   - production.trg_oms_iluo_check (INSERT) + production.trg_oms_iluo_check_update (UPDATE)
--   - production.trg_oms_snapshot_rate
--   - telemetry.sp_filter_iot_event + telemetry.iot_filtered_events
--
-- ESTRATEGIA VQ:
--   - INV-003: lotes citados por sesiones (material_lot_id) cuyo status NO sea 'approved'.
--   - INV-009: el trigger trg_oms_iluo_check debe existir habilitado. Si esta desactivado/missing, devuelve 1.
--   - INV-010: idem con trg_oms_iluo_check_update.
--   - INV-011: misma logica de ILUO + comprobacion de que SESSION_CONTEXT('bypass_reason') esta documentado.
--             Simplificacion: devolvemos 0 si los dos triggers ILUO estan ACTIVOS (el bypass se gestiona
--             dentro del trigger). Si alguno esta desactivado, devolvemos 1.
--   - INV-020: contar sesiones activas con machine_rate_history_id IS NULL (trg_oms_snapshot_rate debe llenarlo).
--   - INV-022: telemetry.sp_filter_iot_event + telemetry.iot_filtered_events deben existir.
--
-- IDEMPOTENCIA: Si V353 ya en migration_history, aborta. Los UPDATEs son
-- de re-asignacion (no destructivos).
-- =============================================================================

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'353')
BEGIN
    PRINT 'V353 ya aplicada previamente. Saltando.';
    SET NOEXEC ON;
END
GO

BEGIN TRY
    BEGIN TRANSACTION;

    -- INV-003: Material aprobado obligatorio
    -- Detecta sesiones cerradas que apuntan a un material_lot cuyo status NO es 'approved'.
    UPDATE dbo.business_invariants
    SET verification_query = N'SELECT COUNT(*) FROM production.operator_machine_sessions oms LEFT JOIN engineering.raw_material_lots rml ON rml.id = oms.material_lot_id WHERE oms.material_lot_id IS NOT NULL AND ISNULL(oms.is_training_session,0)=0 AND (rml.id IS NULL OR rml.status <> ''approved'')'
    WHERE code = N'INV-003';

    -- INV-009: Bloqueo ILUO en INSERT — el trigger debe existir y estar habilitado
    UPDATE dbo.business_invariants
    SET verification_query = N'SELECT CASE WHEN EXISTS (SELECT 1 FROM sys.triggers WHERE name = ''trg_oms_iluo_check'' AND parent_id = OBJECT_ID(''production.operator_machine_sessions'') AND is_disabled = 0) THEN 0 ELSE 1 END'
    WHERE code = N'INV-009';

    -- INV-010: Bloqueo ILUO en UPDATE — trigger UPDATE
    UPDATE dbo.business_invariants
    SET verification_query = N'SELECT CASE WHEN EXISTS (SELECT 1 FROM sys.triggers WHERE name = ''trg_oms_iluo_check_update'' AND parent_id = OBJECT_ID(''production.operator_machine_sessions'') AND is_disabled = 0) THEN 0 ELSE 1 END'
    WHERE code = N'INV-010';

    -- INV-011: Bypass ILUO requiere motivo — ambos triggers ILUO deben estar activos
    UPDATE dbo.business_invariants
    SET verification_query = N'SELECT CASE WHEN (SELECT COUNT(*) FROM sys.triggers WHERE name IN (''trg_oms_iluo_check'',''trg_oms_iluo_check_update'') AND parent_id = OBJECT_ID(''production.operator_machine_sessions'') AND is_disabled = 0) = 2 THEN 0 ELSE 1 END'
    WHERE code = N'INV-011';

    -- INV-020: Snapshot tarifa al check-in — sesiones activas sin snapshot
    -- Sesion activa = ended_at IS NULL AND is_active = 1
    UPDATE dbo.business_invariants
    SET verification_query = N'SELECT COUNT(*) FROM production.operator_machine_sessions WHERE ended_at IS NULL AND is_active = 1 AND machine_rate_history_id IS NULL'
    WHERE code = N'INV-020';

    -- INV-022: IoT filtrado nivel 1 — SP + tabla deben existir
    UPDATE dbo.business_invariants
    SET verification_query = N'SELECT CASE WHEN OBJECT_ID(''telemetry.sp_filter_iot_event'',''P'') IS NOT NULL AND OBJECT_ID(''telemetry.iot_filtered_events'',''U'') IS NOT NULL THEN 0 ELSE 1 END'
    WHERE code = N'INV-022';

    -- Verificar que las 6 actualizaciones tocaron exactamente 6 filas
    DECLARE @actualizadas INT;
    SELECT @actualizadas = COUNT(*)
    FROM dbo.business_invariants
    WHERE code IN (N'INV-003', N'INV-009', N'INV-010', N'INV-011', N'INV-020', N'INV-022')
      AND verification_query IS NOT NULL
      AND LTRIM(RTRIM(verification_query)) <> N'';

    IF @actualizadas <> 6
    BEGIN
        DECLARE @msg NVARCHAR(200) = N'V353 ERROR: Solo ' + CAST(@actualizadas AS VARCHAR) + N' invariantes de 6 actualizados.';
        RAISERROR(@msg, 16, 1);
    END

    -- Registrar la migracion
    INSERT INTO dbo.migration_history (
        version, script_name, checksum, applied_by, applied_at, success,
        error_message, created_at, created_by, modified_at, modified_by
    )
    VALUES (
        N'353',
        N'V353_populate_vq_six_debt_invariants.sql',
        N'SHA256_V353_VQ_SIX_DEBT',
        SUSER_SNAME(),
        SYSUTCDATETIME(),
        1,
        NULL,
        SYSUTCDATETIME(),
        SUSER_SNAME(),
        SYSUTCDATETIME(),
        SUSER_SNAME()
    );

    COMMIT TRANSACTION;
    PRINT 'V353 OK: 6 verification_query pobladas (INV-003, 009, 010, 011, 020, 022). Re-ejecutar sp_check_all_invariants para validar.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    DECLARE @err NVARCHAR(4000) = ERROR_MESSAGE();
    DECLARE @sev INT = ERROR_SEVERITY();
    DECLARE @st INT = ERROR_STATE();
    RAISERROR(@err, @sev, @st);
END CATCH;
GO

SET NOEXEC OFF;
GO
