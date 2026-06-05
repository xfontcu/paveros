-- ============================================================================
-- MIGRATION V246: Visual Management — Balizas LED + Andon + Pick-to-Light
-- Date: 2026-05-10
-- Purpose: Cumplir ERS Nexus 4.0 §5: Gestion visual con LEDs/balizas que
--          reflejan el estado del Triple Check, eventos andon para llamadas
--          de operario, y picking guiado por luz.
-- ============================================================================

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

PRINT '============================================================================';
PRINT 'MIGRATION V246: Visual Management';
PRINT '============================================================================';
GO

-- ============================================================================
-- BLOQUE 1: Schema visual_management
-- ============================================================================

IF SCHEMA_ID('visual_management') IS NULL
    EXEC('CREATE SCHEMA visual_management AUTHORIZATION dbo');
PRINT '  [OK] Schema visual_management verificado.';
GO

-- ============================================================================
-- BLOQUE 2: Tabla led_devices — catalogo de balizas fisicas
-- ============================================================================

IF OBJECT_ID('visual_management.led_devices', 'U') IS NULL
BEGIN
    CREATE TABLE visual_management.led_devices (
        id                 UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_led_id DEFAULT NEWSEQUENTIALID(),
        device_code        NVARCHAR(40)     NOT NULL,
        device_type        NVARCHAR(30)     NOT NULL,
        machine_id         UNIQUEIDENTIFIER NULL,
        department_id      UNIQUEIDENTIFIER NULL,
        company_id         UNIQUEIDENTIFIER NOT NULL,
        location_label     NVARCHAR(200)    NULL,
        ip_address         VARCHAR(45)      NULL,
        mqtt_topic         NVARCHAR(200)    NULL,
        is_active          BIT              NOT NULL CONSTRAINT DF_led_active DEFAULT 1,
        created_at         DATETIME2        NOT NULL CONSTRAINT DF_led_at DEFAULT SYSUTCDATETIME(),
        CONSTRAINT PK_led_devices PRIMARY KEY (id),
        CONSTRAINT UQ_led_device_code UNIQUE (device_code),
        CONSTRAINT FK_led_machine FOREIGN KEY (machine_id) REFERENCES master.machines(id),
        CONSTRAINT FK_led_department FOREIGN KEY (department_id) REFERENCES master.departments(id),
        CONSTRAINT FK_led_company FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id),
        CONSTRAINT CK_led_type CHECK (device_type IN
            ('beacon_triple_check','andon_button','pick_to_light','status_light','dashboard_screen'))
    );
    CREATE INDEX IX_led_machine ON visual_management.led_devices(machine_id) WHERE is_active = 1;
    PRINT '  [OK] visual_management.led_devices creada.';
END
ELSE PRINT '  [SKIP] led_devices ya existe.';
GO

-- ============================================================================
-- BLOQUE 3: Tabla led_states — estado actual de cada baliza
-- ============================================================================

IF OBJECT_ID('visual_management.led_states', 'U') IS NULL
BEGIN
    CREATE TABLE visual_management.led_states (
        id                 UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_lst_id DEFAULT NEWSEQUENTIALID(),
        device_id          UNIQUEIDENTIFIER NOT NULL,
        color              NVARCHAR(20)     NOT NULL,
        pattern            NVARCHAR(20)     NOT NULL CONSTRAINT DF_lst_pattern DEFAULT 'solid',
        message            NVARCHAR(200)    NULL,
        triggered_by       UNIQUEIDENTIFIER NULL,
        triggered_at       DATETIME2        NOT NULL CONSTRAINT DF_lst_at DEFAULT SYSUTCDATETIME(),
        cleared_at         DATETIME2        NULL,
        related_session_id UNIQUEIDENTIFIER NULL,
        related_entity_type NVARCHAR(50)    NULL,
        related_entity_id  UNIQUEIDENTIFIER NULL,
        CONSTRAINT PK_led_states PRIMARY KEY (id),
        CONSTRAINT FK_lst_device FOREIGN KEY (device_id) REFERENCES visual_management.led_devices(id),
        CONSTRAINT FK_lst_triggered_by FOREIGN KEY (triggered_by) REFERENCES box00_adn.staff(id),
        CONSTRAINT CK_lst_color CHECK (color IN ('green','yellow','orange','red','blue','white','off')),
        CONSTRAINT CK_lst_pattern CHECK (pattern IN ('solid','blink_slow','blink_fast','pulse','rotate','off'))
    );
    CREATE INDEX IX_lst_device_active ON visual_management.led_states(device_id) WHERE cleared_at IS NULL;
    PRINT '  [OK] visual_management.led_states creada.';
END
ELSE PRINT '  [SKIP] led_states ya existe.';
GO

-- ============================================================================
-- BLOQUE 4: Tabla andon_events — llamadas/alertas del operario
-- ============================================================================

IF OBJECT_ID('visual_management.andon_events', 'U') IS NULL
BEGIN
    CREATE TABLE visual_management.andon_events (
        id                  UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_andon_id DEFAULT NEWSEQUENTIALID(),
        machine_id          UNIQUEIDENTIFIER NULL,
        department_id       UNIQUEIDENTIFIER NULL,
        company_id          UNIQUEIDENTIFIER NOT NULL,
        triggered_by        UNIQUEIDENTIFIER NULL,
        event_category      NVARCHAR(30)     NOT NULL,
        urgency             NVARCHAR(20)     NOT NULL,
        message             NVARCHAR(500)    NULL,
        status              NVARCHAR(20)     NOT NULL CONSTRAINT DF_andon_status DEFAULT 'open',
        triggered_at        DATETIME2        NOT NULL CONSTRAINT DF_andon_at DEFAULT SYSUTCDATETIME(),
        acknowledged_by     UNIQUEIDENTIFIER NULL,
        acknowledged_at     DATETIME2        NULL,
        resolved_by         UNIQUEIDENTIFIER NULL,
        resolved_at         DATETIME2        NULL,
        resolution_notes    NVARCHAR(1000)   NULL,
        related_session_id  UNIQUEIDENTIFIER NULL,
        CONSTRAINT PK_andon_events PRIMARY KEY (id),
        CONSTRAINT FK_andon_machine FOREIGN KEY (machine_id) REFERENCES master.machines(id),
        CONSTRAINT FK_andon_dept FOREIGN KEY (department_id) REFERENCES master.departments(id),
        CONSTRAINT FK_andon_company FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id),
        CONSTRAINT FK_andon_triggered FOREIGN KEY (triggered_by) REFERENCES box00_adn.staff(id),
        CONSTRAINT FK_andon_ack FOREIGN KEY (acknowledged_by) REFERENCES box00_adn.staff(id),
        CONSTRAINT FK_andon_resolved FOREIGN KEY (resolved_by) REFERENCES box00_adn.staff(id),
        CONSTRAINT CK_andon_category CHECK (event_category IN
            ('quality_issue','machine_breakdown','material_shortage','tooling_issue',
             'safety_concern','help_required','setup_assistance','other')),
        CONSTRAINT CK_andon_urgency CHECK (urgency IN ('info','low','medium','high','critical')),
        CONSTRAINT CK_andon_status CHECK (status IN ('open','acknowledged','in_progress','resolved','cancelled'))
    );
    CREATE INDEX IX_andon_open ON visual_management.andon_events(machine_id, urgency) WHERE status IN ('open','acknowledged','in_progress');
    PRINT '  [OK] visual_management.andon_events creada.';
END
ELSE PRINT '  [SKIP] andon_events ya existe.';
GO

-- ============================================================================
-- BLOQUE 5: Tabla pick_to_light_orders
-- ============================================================================

IF OBJECT_ID('visual_management.pick_to_light_orders', 'U') IS NULL
BEGIN
    CREATE TABLE visual_management.pick_to_light_orders (
        id                  UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_ptl_id DEFAULT NEWSEQUENTIALID(),
        location_id         UNIQUEIDENTIFIER NULL,
        item_id             UNIQUEIDENTIFIER NULL,
        item_code           NVARCHAR(50)     NOT NULL,
        quantity_to_pick    INT              NOT NULL,
        quantity_picked     INT              NOT NULL CONSTRAINT DF_ptl_picked DEFAULT 0,
        status              NVARCHAR(20)     NOT NULL CONSTRAINT DF_ptl_status DEFAULT 'pending',
        related_wo_id       UNIQUEIDENTIFIER NULL,
        related_of_id       UNIQUEIDENTIFIER NULL,
        led_device_id       UNIQUEIDENTIFIER NULL,
        triggered_at        DATETIME2        NOT NULL CONSTRAINT DF_ptl_at DEFAULT SYSUTCDATETIME(),
        completed_at        DATETIME2        NULL,
        picked_by           UNIQUEIDENTIFIER NULL,
        company_id          UNIQUEIDENTIFIER NOT NULL,
        CONSTRAINT PK_ptl_orders PRIMARY KEY (id),
        CONSTRAINT FK_ptl_picker FOREIGN KEY (picked_by) REFERENCES box00_adn.staff(id),
        CONSTRAINT FK_ptl_company FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id),
        CONSTRAINT FK_ptl_led FOREIGN KEY (led_device_id) REFERENCES visual_management.led_devices(id),
        CONSTRAINT CK_ptl_qty CHECK (quantity_to_pick > 0 AND quantity_picked >= 0 AND quantity_picked <= quantity_to_pick),
        CONSTRAINT CK_ptl_status CHECK (status IN ('pending','active','partial','completed','cancelled'))
    );
    CREATE INDEX IX_ptl_pending ON visual_management.pick_to_light_orders(status) WHERE status IN ('pending','active');
    PRINT '  [OK] visual_management.pick_to_light_orders creada.';
END
ELSE PRINT '  [SKIP] pick_to_light_orders ya existe.';
GO

-- ============================================================================
-- BLOQUE 6: SP sp_set_led_for_machine — actualizar baliza segun Triple Check
-- ============================================================================

CREATE OR ALTER PROCEDURE visual_management.sp_set_led_for_machine
    @machine_id  UNIQUEIDENTIFIER,
    @triple_check_result NVARCHAR(20),  -- 'passed' | 'failed'
    @triggered_by UNIQUEIDENTIFIER = NULL,
    @related_entity_type NVARCHAR(50) = NULL,
    @related_entity_id UNIQUEIDENTIFIER = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @device_id UNIQUEIDENTIFIER = (
        SELECT TOP 1 id FROM visual_management.led_devices
        WHERE machine_id = @machine_id AND device_type = 'beacon_triple_check' AND is_active = 1
    );

    IF @device_id IS NULL
    BEGIN
        -- No hay baliza configurada — no es error, solo log
        PRINT N'[INFO] No hay beacon_triple_check para esta maquina';
        RETURN;
    END

    -- Cerrar estado anterior
    UPDATE visual_management.led_states
    SET cleared_at = SYSUTCDATETIME()
    WHERE device_id = @device_id AND cleared_at IS NULL;

    -- Insertar nuevo estado
    DECLARE @color NVARCHAR(20), @pattern NVARCHAR(20), @message NVARCHAR(200);
    IF @triple_check_result = 'passed'
    BEGIN
        SET @color = 'green';
        SET @pattern = 'solid';
        SET @message = N'Triple Check OK - autorizado';
    END
    ELSE
    BEGIN
        SET @color = 'red';
        SET @pattern = 'blink_slow';
        SET @message = N'Triple Check FAILED - bloqueado';
    END

    INSERT INTO visual_management.led_states
        (device_id, color, pattern, message, triggered_by,
         related_entity_type, related_entity_id)
    VALUES
        (@device_id, @color, @pattern, @message, @triggered_by,
         @related_entity_type, @related_entity_id);

    SELECT @device_id AS device_id, @color AS color, @pattern AS pattern;
END;
GO

PRINT '  [OK] sp_set_led_for_machine creado.';
GO

-- ============================================================================
-- BLOQUE 7: SP sp_andon_call — operario llama por andon
-- ============================================================================

CREATE OR ALTER PROCEDURE visual_management.sp_andon_call
    @triggered_by    UNIQUEIDENTIFIER,
    @event_category  NVARCHAR(30),
    @urgency         NVARCHAR(20)     = 'medium',
    @machine_id      UNIQUEIDENTIFIER = NULL,
    @message         NVARCHAR(500)    = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @company_id UNIQUEIDENTIFIER, @department_id UNIQUEIDENTIFIER;
    SELECT @company_id = company_id, @department_id = department_id
    FROM box00_adn.staff WHERE id = @triggered_by;

    DECLARE @new_id UNIQUEIDENTIFIER = NEWID();

    INSERT INTO visual_management.andon_events
        (id, machine_id, department_id, company_id, triggered_by,
         event_category, urgency, message)
    VALUES
        (@new_id, @machine_id, @department_id, @company_id, @triggered_by,
         @event_category, @urgency, @message);

    -- Audit en notario para urgency >= high
    IF @urgency IN ('high','critical')
    BEGIN
        INSERT INTO security.notary_validations
            (level_scope, scope_id, entity_type, entity_id, validation_type,
             validation_result, validated_by, validation_method,
             evidence_payload, company_id)
        VALUES
            ('department', ISNULL(@department_id, @company_id),
             'visual_management.andon_events', @new_id, 'ANDON_HIGH_URGENCY',
             'passed', @triggered_by, 'manual',
             CONCAT(N'{"category":"', @event_category, N'","urgency":"', @urgency,
                    N'","message":"', LEFT(ISNULL(@message, N''), 200), N'"}'),
             @company_id);
    END

    SELECT @new_id AS andon_event_id;
END;
GO

PRINT '  [OK] sp_andon_call creado.';
GO

-- ============================================================================
-- BLOQUE 8: Vista v_visual_status — estado consolidado planta tiempo real
-- ============================================================================

CREATE OR ALTER VIEW visual_management.v_visual_status
AS
SELECT
    m.asset_code,
    m.name AS machine_name,
    d.department_code,
    -- LED actual (si hay baliza)
    (SELECT TOP 1 ls.color FROM visual_management.led_states ls
     INNER JOIN visual_management.led_devices ld ON ld.id = ls.device_id
     WHERE ld.machine_id = m.id AND ld.device_type = 'beacon_triple_check'
       AND ls.cleared_at IS NULL ORDER BY ls.triggered_at DESC) AS beacon_color,
    (SELECT TOP 1 ls.message FROM visual_management.led_states ls
     INNER JOIN visual_management.led_devices ld ON ld.id = ls.device_id
     WHERE ld.machine_id = m.id AND ld.device_type = 'beacon_triple_check'
       AND ls.cleared_at IS NULL ORDER BY ls.triggered_at DESC) AS beacon_message,
    -- Andon pendiente
    (SELECT COUNT(*) FROM visual_management.andon_events
     WHERE machine_id = m.id AND status IN ('open','acknowledged','in_progress')) AS andon_open_count,
    -- Pick-to-light pendiente
    (SELECT COUNT(*) FROM visual_management.pick_to_light_orders ptl
     INNER JOIN visual_management.led_devices ld ON ld.id = ptl.led_device_id
     WHERE ld.machine_id = m.id AND ptl.status IN ('pending','active')) AS pick_pending
FROM master.machines m
LEFT JOIN master.departments d ON d.id = m.department_id
WHERE m.is_active = 1;
GO

PRINT '  [OK] v_visual_status creada.';
GO

PRINT '============================================================================';
PRINT 'V246 COMPLETADA — Visual Management';
PRINT '  Tablas: led_devices, led_states, andon_events, pick_to_light_orders';
PRINT '  SPs:    sp_set_led_for_machine, sp_andon_call';
PRINT '  Vista:  v_visual_status';
PRINT '  Cumple ERS Nexus 4.0 §5.';
PRINT '============================================================================';
GO
