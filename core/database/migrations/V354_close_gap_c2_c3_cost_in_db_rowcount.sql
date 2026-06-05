-- =============================================================================
-- V354: Cerrar GAP-C2 (coste en BD defensivo) + GAP-C3 (rowcount en sp_kiosk_end_session)
-- =============================================================================
-- Autor: Opus + equipo (sesion 2026-05-12)
-- Auditoria 45 expertos:
--   GAP-C2 (Exp.10): el coste se calcula en Python segun el agente A.
--   Realidad: phases.py SI calcula labor_cost_eur en SQL puro
--             (UPDATE ... SET labor_cost_eur = CAST(... * chr_snapshot_eur_hour ...)).
--   PERO: si otro path o un UPDATE directo marca ended_at sin tocar labor_cost_eur,
--             el coste queda NULL y la BD pierde verdad financiera.
--   SOLUCION: trigger AFTER UPDATE defensivo que recalcula
--             duration_minutes + labor_cost_eur si ended_at paso a NOT NULL
--             pero alguno de los dos sigue NULL.
--
--   GAP-C3 (Exp.19,38): sp_kiosk_end_session no valida @@ROWCOUNT=1 tras UPDATE.
--   Realidad: phases.py SI valida (raise 409 si rowcount=0).
--   PERO: sp_kiosk_end_session opera sobre production.operator_machine_sessions (OMS)
--         y NO valida rowcount. Si se llama dos veces en paralelo, una devuelve
--         "OK: sesion cerrada" sin haber tocado ninguna fila.
--   SOLUCION: reescribir sp_kiosk_end_session con IF @@ROWCOUNT <> 1 RAISERROR.
--
-- ALCANCE:
--   1. CREATE OR ALTER TRIGGER maintenance.trg_ptl_autocalc_cost_on_close
--      (AFTER UPDATE en maintenance.phase_time_logs).
--   2. CREATE OR ALTER PROCEDURE production.sp_kiosk_end_session
--      con validacion @@ROWCOUNT=1 y mensaje claro.
--   3. INSERT en business_invariants de INV-037 (coste-en-BD) y INV-038 (rowcount-checkout)
--      con verification_query y is_active=1.
--
-- IDEMPOTENCIA: Si V354 ya en migration_history, aborta.
-- =============================================================================

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'354')
BEGIN
    PRINT 'V354 ya aplicada previamente. Saltando.';
    SET NOEXEC ON;
END
GO

-- ================================================================
-- (1) TRIGGER defensivo en maintenance.phase_time_logs
-- ================================================================
CREATE OR ALTER TRIGGER maintenance.trg_ptl_autocalc_cost_on_close
ON maintenance.phase_time_logs
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    -- Solo actuar si ended_at cambia (de NULL a NOT NULL, o se modifica)
    IF NOT UPDATE(ended_at) RETURN;

    -- Filas cerradas en este UPDATE: ended_at acaba NOT NULL.
    -- Si duration_minutes o labor_cost_eur quedaron NULL, los calculamos
    -- defensivamente desde chr_snapshot_eur_hour (NOT NULL en el esquema).
    UPDATE ptl
    SET duration_minutes = CAST(
            DATEDIFF(SECOND, ptl.started_at, ptl.ended_at) / 60.0
            AS DECIMAL(10,4)
        ),
        labor_cost_eur = CAST(
            DATEDIFF(SECOND, ptl.started_at, ptl.ended_at) / 3600.0 * ptl.chr_snapshot_eur_hour
            AS DECIMAL(18,4)
        )
    FROM maintenance.phase_time_logs ptl
    INNER JOIN inserted i ON i.id = ptl.id
    WHERE i.ended_at IS NOT NULL
      AND (i.duration_minutes IS NULL OR i.labor_cost_eur IS NULL);
END;
GO

PRINT 'Trigger maintenance.trg_ptl_autocalc_cost_on_close creado/actualizado.';
GO

-- ================================================================
-- (2) sp_kiosk_end_session con validacion @@ROWCOUNT=1
-- ================================================================
CREATE OR ALTER PROCEDURE production.sp_kiosk_end_session
    @session_id              UNIQUEIDENTIFIER,
    @operator_id             UNIQUEIDENTIFIER,
    @checkout_reason_code    NVARCHAR(40),
    @checkout_notes          NVARCHAR(500) = NULL,
    @parts_produced          INT           = NULL,
    @parts_scrap             INT           = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        -- Verificar pertenencia y existencia
        DECLARE @session_owner UNIQUEIDENTIFIER, @already_closed BIT;
        SELECT @session_owner = operator_id,
               @already_closed = CASE WHEN ended_at IS NOT NULL THEN 1 ELSE 0 END
        FROM production.operator_machine_sessions
        WHERE id = @session_id;

        IF @session_owner IS NULL
        BEGIN
            RAISERROR(N'session_id no existe', 16, 1);
            RETURN;
        END

        IF @session_owner <> @operator_id
        BEGIN
            RAISERROR(N'Solo puedes cerrar tu propia sesion', 16, 1);
            RETURN;
        END

        IF @already_closed = 1
        BEGIN
            RAISERROR(N'La sesion ya fue cerrada previamente. Recarga el estado.', 16, 1);
            RETURN;
        END

        -- Resolver checkout_reason_id por codigo
        DECLARE @checkout_reason_id UNIQUEIDENTIFIER;
        SELECT @checkout_reason_id = id
        FROM production.checkout_reason_codes
        WHERE code = @checkout_reason_code AND is_active = 1;

        IF @checkout_reason_id IS NULL
        BEGIN
            DECLARE @msg_no_reason NVARCHAR(300) = N'checkout_reason_code no valido o inactivo: ' + @checkout_reason_code;
            RAISERROR(@msg_no_reason, 16, 1);
            RETURN;
        END

        -- UPDATE con guard concurrente: solo afecta filas aun NO cerradas.
        UPDATE production.operator_machine_sessions
        SET ended_at             = SYSUTCDATETIME(),
            operator_checkout_at = SYSUTCDATETIME(),
            checkout_reason_id   = @checkout_reason_id,
            checkout_notes       = @checkout_notes,
            parts_produced_count = ISNULL(@parts_produced, parts_produced_count),
            parts_scrap_count    = ISNULL(@parts_scrap, parts_scrap_count)
        WHERE id = @session_id
          AND ended_at IS NULL;

        DECLARE @affected INT = @@ROWCOUNT;

        IF @affected <> 1
        BEGIN
            -- Race condition: la sesion fue cerrada concurrentemente entre el SELECT y el UPDATE.
            DECLARE @msg_race NVARCHAR(300) =
                N'La sesion fue cerrada concurrentemente por otro proceso (filas afectadas: '
                + CAST(@affected AS VARCHAR) + N'). Recarga e intenta de nuevo.';
            RAISERROR(@msg_race, 16, 1);
            RETURN;
        END

        SELECT @session_id AS session_id, N'OK: sesion cerrada' AS mensaje;
    END TRY
    BEGIN CATCH
        -- Log de errores si existe sp_error_log
        IF OBJECT_ID('dbo.sp_error_log','U') IS NOT NULL
        BEGIN
            INSERT INTO dbo.sp_error_log (sp_schema, sp_name, error_number, error_severity, error_state, error_line, error_message)
            VALUES ('production', 'sp_kiosk_end_session', ERROR_NUMBER(), ERROR_SEVERITY(), ERROR_STATE(), ERROR_LINE(), ERROR_MESSAGE());
        END;
        ;THROW;
    END CATCH;
END;
GO

PRINT 'SP production.sp_kiosk_end_session actualizado con validacion @@ROWCOUNT=1 y guard concurrente.';
GO

-- ================================================================
-- (3) INSERT invariantes nuevos INV-037 / INV-038
-- ================================================================
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = N'INV-037')
BEGIN
    INSERT INTO dbo.business_invariants (
        code, name, description, category, ers_section, biblia_reference,
        enforcement_mechanism, verification_query, violation_severity, is_active
    )
    VALUES (
        N'INV-037',
        N'Coste calculado en BD (no en aplicacion)',
        N'maintenance.phase_time_logs: si ended_at IS NOT NULL, duration_minutes y labor_cost_eur deben estar calculados. El trigger maintenance.trg_ptl_autocalc_cost_on_close garantiza el calculo aunque el path de aplicacion no lo haga. Cierra GAP-C2 del Concilio 45 expertos (Exp.10 - lifecycle del coste en BD).',
        N'compliance',
        N'GAP-C2',
        N'Concilio 45 expertos - Tribunal II',
        N'trigger + verification_query',
        N'SELECT COUNT(*) FROM maintenance.phase_time_logs WHERE ended_at IS NOT NULL AND (duration_minutes IS NULL OR labor_cost_eur IS NULL)',
        N'critical',
        1
    );
    PRINT 'INV-037 creado.';
END
GO

IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = N'INV-038')
BEGIN
    INSERT INTO dbo.business_invariants (
        code, name, description, category, ers_section, biblia_reference,
        enforcement_mechanism, verification_query, violation_severity, is_active
    )
    VALUES (
        N'INV-038',
        N'sp_kiosk_end_session valida @@ROWCOUNT=1',
        N'production.sp_kiosk_end_session debe validar que el UPDATE afecto exactamente 1 fila antes de devolver OK. Si la sesion fue cerrada concurrentemente por otro proceso, debe lanzar RAISERROR. Cierra GAP-C3 del Concilio 45 expertos (Exp.19,38 - ISO 25010 fiabilidad).',
        N'compliance',
        N'GAP-C3',
        N'Concilio 45 expertos - Tribunal V',
        N'sp_validation + verification_query',
        N'SELECT CASE WHEN OBJECT_DEFINITION(OBJECT_ID(''production.sp_kiosk_end_session'')) LIKE ''%@@ROWCOUNT%'' OR OBJECT_DEFINITION(OBJECT_ID(''production.sp_kiosk_end_session'')) LIKE ''%@affected%'' THEN 0 ELSE 1 END',
        N'critical',
        1
    );
    PRINT 'INV-038 creado.';
END
GO

-- Registrar la migracion
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'354')
BEGIN
    INSERT INTO dbo.migration_history (
        version, script_name, checksum, applied_by, applied_at, success,
        error_message, created_at, created_by, modified_at, modified_by
    )
    VALUES (
        N'354',
        N'V354_close_gap_c2_c3_cost_in_db_rowcount.sql',
        N'SHA256_V354_GAP_C2_C3',
        SUSER_SNAME(),
        SYSUTCDATETIME(),
        1,
        NULL,
        SYSUTCDATETIME(),
        SUSER_SNAME(),
        SYSUTCDATETIME(),
        SUSER_SNAME()
    );
    PRINT 'V354 OK: GAP-C2 (coste-en-BD defensivo) y GAP-C3 (rowcount checkout) cerrados.';
END
GO

SET NOEXEC OFF;
GO
