-- ============================================================================
-- MIGRATION V244: Fichaje continuo (Tiempo Corrido) — sin estado inactivo
-- Date: 2026-05-10
-- Purpose: Cumplir ERS Nexus 4.0 §2.A: "No existe el estado Inactivo. Al abrir
--          una nueva tarea, el sistema cierra automaticamente la anterior."
--          Sustituye sp_kiosk_start_session original (que bloqueaba si habia
--          sesion activa) por uno que cierra la anterior con SHIFT_CHANGE
--          y registra continuidad temporal.
-- ============================================================================

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

PRINT '============================================================================';
PRINT 'MIGRATION V244: Fichaje continuo (Tiempo Corrido)';
PRINT '============================================================================';
GO

-- ============================================================================
-- BLOQUE 1: Reemplazar sp_kiosk_start_session con cierre auto de anterior
-- ============================================================================

CREATE OR ALTER PROCEDURE production.sp_kiosk_start_session
    @operator_id           UNIQUEIDENTIFIER,
    @machine_id            UNIQUEIDENTIFIER,
    @work_instruction_id   UNIQUEIDENTIFIER = NULL,
    @cnc_program_name      NVARCHAR(200)    = NULL,
    @cnc_program_version   NVARCHAR(50)     = NULL,
    @material_lot_id       UNIQUEIDENTIFIER = NULL,
    @is_training           BIT              = 0,
    @auto_close_reason     NVARCHAR(40)     = N'SHIFT_CHANGE'
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @company_id UNIQUEIDENTIFIER, @department_id UNIQUEIDENTIFIER;
    SELECT @company_id = company_id, @department_id = department_id
    FROM master.machines WHERE id = @machine_id;

    IF @company_id IS NULL
    BEGIN
        DECLARE @msg_no_machine NVARCHAR(200) = N'Maquina no encontrada o desactivada.';
        RAISERROR(@msg_no_machine, 16, 1);
        RETURN;
    END

    BEGIN TRANSACTION;

    -- ----- ERS §2.A: Cerrar AUTO la sesion activa anterior si existe -----
    DECLARE @prev_session UNIQUEIDENTIFIER, @prev_machine UNIQUEIDENTIFIER;
    SELECT TOP 1
        @prev_session = id,
        @prev_machine = machine_id
    FROM production.operator_machine_sessions
    WHERE operator_id = @operator_id AND ended_at IS NULL AND is_active = 1
    ORDER BY started_at DESC;

    DECLARE @reason_id UNIQUEIDENTIFIER;
    IF @prev_session IS NOT NULL
    BEGIN
        SELECT @reason_id = id FROM production.checkout_reason_codes WHERE code = @auto_close_reason;
        IF @reason_id IS NULL
            SELECT @reason_id = id FROM production.checkout_reason_codes WHERE code = 'SHIFT_CHANGE';

        UPDATE production.operator_machine_sessions
        SET ended_at             = SYSUTCDATETIME(),
            operator_checkout_at = SYSUTCDATETIME(),
            checkout_reason_id   = @reason_id,
            checkout_notes       = N'Auto-cierre por inicio de nueva sesion (Tiempo Corrido)'
        WHERE id = @prev_session;

        -- Audit en notario y audit_ledger
        INSERT INTO maintenance.audit_ledger
            (table_name, record_id, action, new_values, performed_by, performed_at,
             company_id, is_active, created_at, modified_at)
        VALUES
            ('production.operator_machine_sessions', @prev_session,
             'AUTO_CLOSE_TIEMPO_CORRIDO',
             CONCAT(N'{"new_session_pending":true,"new_machine_id":"', CAST(@machine_id AS NVARCHAR(36)), N'"}'),
             @operator_id, SYSUTCDATETIME(), @company_id, 1, SYSUTCDATETIME(), SYSUTCDATETIME());
    END

    -- ----- Insertar nueva sesion -----
    DECLARE @new_id UNIQUEIDENTIFIER = NEWID();

    INSERT INTO production.operator_machine_sessions
        (id, operator_id, machine_id, role, started_at, operator_checkin_at,
         cost_allocation_pct, is_active, created_at, company_id, department_id,
         work_instruction_id, cnc_program_name, cnc_program_version,
         material_lot_id, is_training_session)
    VALUES
        (@new_id, @operator_id, @machine_id, 'primary',
         SYSUTCDATETIME(), SYSUTCDATETIME(),
         100.00, 1, SYSUTCDATETIME(), @company_id, @department_id,
         @work_instruction_id, @cnc_program_name, @cnc_program_version,
         @material_lot_id, @is_training);

    COMMIT TRANSACTION;

    SELECT
        @new_id        AS new_session_id,
        @prev_session  AS prev_session_closed,
        N'OK: sesion iniciada (tiempo corrido)' AS mensaje;
END;
GO

PRINT '  [OK] sp_kiosk_start_session reemplazada con cierre auto Tiempo Corrido.';
GO

-- ============================================================================
-- BLOQUE 2: Vista v_continuity_check — verifica que cada operario tiene
-- continuidad temporal (no hay gaps no justificados entre sesiones)
-- ============================================================================

CREATE OR ALTER VIEW production.v_session_continuity
AS
;WITH ordered AS (
    SELECT
        operator_id,
        id,
        started_at,
        ended_at,
        LAG(ended_at)    OVER (PARTITION BY operator_id ORDER BY started_at) AS prev_ended_at,
        LAG(id)          OVER (PARTITION BY operator_id ORDER BY started_at) AS prev_session_id
    FROM production.operator_machine_sessions
    WHERE is_active = 1
)
SELECT
    operator_id,
    prev_session_id,
    id AS session_id,
    prev_ended_at,
    started_at,
    DATEDIFF(SECOND, prev_ended_at, started_at) AS gap_seconds,
    CASE
        WHEN prev_ended_at IS NULL THEN 'first_session'
        WHEN DATEDIFF(SECOND, prev_ended_at, started_at) < 0 THEN 'overlap_detected'
        WHEN DATEDIFF(SECOND, prev_ended_at, started_at) <= 60 THEN 'continuous_ok'
        WHEN DATEDIFF(SECOND, prev_ended_at, started_at) <= 600 THEN 'short_gap'
        ELSE 'long_gap_review'
    END AS continuity_status
FROM ordered;
GO

PRINT '  [OK] Vista v_session_continuity creada (deteccion gaps Tiempo Corrido).';
GO

-- ============================================================================
-- BLOQUE 3: Trigger anti-overlap — bloquea INSERT si hay solapamiento
-- ============================================================================

IF OBJECT_ID('production.trg_oms_no_overlap', 'TR') IS NOT NULL
    DROP TRIGGER production.trg_oms_no_overlap;
GO

CREATE TRIGGER production.trg_oms_no_overlap
ON production.operator_machine_sessions
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    -- Detectar overlapping con sesion existente del mismo operario
    IF EXISTS (
        SELECT 1
        FROM inserted i
        INNER JOIN production.operator_machine_sessions existing
            ON existing.operator_id = i.operator_id
           AND existing.id <> i.id
           AND existing.is_active = 1
           AND existing.ended_at IS NULL
           AND existing.started_at <= i.started_at
    )
    BEGIN
        DECLARE @msg NVARCHAR(500) = N'TIEMPO CORRIDO: detectado solapamiento de sesiones del mismo operario. Use sp_kiosk_start_session que cierra la anterior automaticamente.';
        ROLLBACK TRANSACTION;
        RAISERROR(@msg, 16, 1);
        RETURN;
    END
END;
GO

PRINT '  [OK] Trigger trg_oms_no_overlap creado (anti-solapamiento).';
GO

PRINT '============================================================================';
PRINT 'V244 COMPLETADA — Fichaje Tiempo Corrido';
PRINT '  Cumple ERS Nexus 4.0 §2.A: cierre auto + continuidad temporal';
PRINT '============================================================================';
GO
