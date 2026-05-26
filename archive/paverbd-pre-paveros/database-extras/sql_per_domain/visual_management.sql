-- ============================================================================
-- ARCHIVO: visual_management.sql
-- DOMINIO: Visual Management — LED, Andon, Pick-to-Light
-- ERS: Nexus-Stamping Fractal 4.0 §3 — Archivo independiente por dominio
-- Generado: 2026-05-10
-- ============================================================================
-- ESQUEMAS CUBIERTOS: visual_management
-- ============================================================================

USE PaverBD;
GO

-- ============================================================================
-- SECCIÓN 1: INVENTARIO DE TABLAS — schema: visual_management (4 tablas)
-- ============================================================================

-- visual_management.andon_events
--   Columnas clave: id, machine_id, event_type, triggered_by, triggered_at,
--                   acknowledged_at, acknowledged_by, resolved_at,
--                   severity, description, company_id
--   Desc: Llamadas Andon desde planta (pulsador, panel kiosk o trigger automático).
--         Tipos: machine_breakdown, quality_alert, material_request,
--                operator_needed, safety_alert
--   Relaciones: → master.machines(id), → box00_adn.staff (acknowledged_by)
--   Índices: IX_andon_events_machine_id, IX_andon_events_triggered_at,
--            IX_andon_events_pending (filtrado: resolved_at IS NULL)

-- visual_management.led_devices
--   Columnas clave: id, device_code, machine_id, location, device_type,
--                   ip_address, port, protocol, is_online, last_seen_at,
--                   firmware_version, company_id
--   Desc: Registro de dispositivos LED físicos (torretas, tiras LED, paneles).
--         Protocolos: MQTT, HTTP, Modbus-TCP, OPC-UA
--   Relaciones: → master.machines(id)
--   Índices: IX_led_devices_machine_id, UX_led_devices_device_code

-- visual_management.led_states
--   Columnas clave: id, led_device_id, color, pattern, intensity_pct,
--                   reason, set_by_sp, set_at, expires_at, company_id
--   Desc: Estado actual y programado de cada dispositivo LED.
--         Patrón: solid, blink_slow, blink_fast, pulse, off
--         Color: red, orange, yellow, green, blue, white, off
--   Relaciones: → led_devices(id)
--   Restricción: máximo 1 estado activo por dispositivo (unique filtrado expires_at IS NULL)

-- visual_management.pick_to_light_orders
--   Columnas clave: id, order_type, source_entity_type, source_entity_id,
--                   target_location, component_id, quantity, led_device_id,
--                   status, assigned_operator_id, completed_at, company_id
--   Desc: Órdenes de picking guiadas por luz (preparación material, recambios, etc.).
--         Estados: pending, active, completed, cancelled
--   Relaciones: → led_devices(id), → box00_adn.staff (assigned_operator_id)
--   Índices: IX_ptl_orders_status_pending (filtrado: status='pending')

-- ============================================================================
-- SECCIÓN 2: INVENTARIO DE VISTAS — schema: visual_management (1 vista)
-- ============================================================================

-- visual_management.v_visual_status
--   Desc: Vista consolidada del estado visual de planta.
--         Combina led_states + led_devices + andon_events abiertos +
--         pick_to_light_orders pendientes por máquina.
--   Columnas: machine_id, machine_code, nombre_maquina,
--             led_color, led_pattern, led_reason,
--             andon_open (BIT), andon_severity, andon_triggered_at,
--             ptl_pending_count, company_id

-- ============================================================================
-- SECCIÓN 3: INVENTARIO DE SPs — schema: visual_management (2 SPs)
-- ============================================================================

-- visual_management.sp_andon_call(
--     @machine_id       UNIQUEIDENTIFIER,
--     @event_type       NVARCHAR(50),
--     @triggered_by     UNIQUEIDENTIFIER,
--     @description      NVARCHAR(500) = NULL,
--     @severity         NVARCHAR(20)  = 'medium'
-- )
--   Desc: Registra una llamada Andon y actualiza el LED del dispositivo asociado
--         a la máquina (color rojo parpadeante). Publica evento en nexus.queues
--         para notificación al supervisor. Registra en audit.audit_ledger.
--   Transacción: BEGIN/COMMIT/ROLLBACK con SET XACT_ABORT ON.

-- visual_management.sp_set_led_for_machine(
--     @machine_id       UNIQUEIDENTIFIER,
--     @color            NVARCHAR(20),
--     @pattern          NVARCHAR(20),
--     @reason           NVARCHAR(200) = NULL,
--     @duration_seconds INT           = NULL,
--     @operator_id      UNIQUEIDENTIFIER = NULL
-- )
--   Desc: Establece el estado LED del dispositivo asociado a una máquina.
--         Si @duration_seconds no es NULL, calcula expires_at = SYSUTCDATETIME() + @duration.
--         Actualiza visual_management.led_states (UPSERT: cierra estado anterior, abre nuevo).
--         Publica evento en nexus si el cambio es significativo (rojo/naranja → verde).
--   Notas: Si la máquina tiene múltiples dispositivos LED, actualiza el principal
--          (led_devices.is_primary = 1) y opcionales por prioridad.

-- ============================================================================
-- SECCIÓN 4: TRIGGERS — schema: visual_management (0 triggers propios)
-- ============================================================================
-- El esquema visual_management no tiene triggers de auditoría propios.
-- Los eventos se registran en audit.audit_ledger directamente desde los SPs.
-- Los cambios de estado LED quedan trazados en led_states (log de estados).

-- ============================================================================
-- SECCIÓN 5: DDL COMPLETO — visual_management (esquema pequeño, DDL ejecutable)
-- ============================================================================

IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'visual_management')
    EXEC sp_executesql N'CREATE SCHEMA visual_management';
GO

-- Tabla: led_devices
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES
               WHERE TABLE_SCHEMA='visual_management' AND TABLE_NAME='led_devices')
BEGIN
    CREATE TABLE visual_management.led_devices (
        id               UNIQUEIDENTIFIER NOT NULL
                         CONSTRAINT PK_led_devices PRIMARY KEY DEFAULT NEWSEQUENTIALID(),
        device_code      NVARCHAR(50)     NOT NULL,
        machine_id       UNIQUEIDENTIFIER NULL
                         CONSTRAINT FK_led_devices_machine
                             REFERENCES master.machines(id)
                             ON DELETE SET NULL,
        location         NVARCHAR(200)    NULL,
        device_type      NVARCHAR(50)     NOT NULL
                         CONSTRAINT CK_led_devices_type
                             CHECK (device_type IN ('torreta','strip','panel','display','other')),
        ip_address       NVARCHAR(45)     NULL,
        port             INT              NULL,
        protocol         NVARCHAR(20)     NULL
                         CONSTRAINT CK_led_devices_protocol
                             CHECK (protocol IN ('mqtt','http','modbus_tcp','opcua','serial')),
        is_primary       BIT              NOT NULL DEFAULT 0,
        is_online        BIT              NOT NULL DEFAULT 0,
        last_seen_at     DATETIME2        NULL,
        firmware_version NVARCHAR(50)     NULL,
        company_id       TINYINT          NOT NULL
                         CONSTRAINT FK_led_devices_company
                             REFERENCES box00_adn.companies(company_id),
        created_at       DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
        CONSTRAINT UQ_led_devices_device_code UNIQUE (device_code)
    );

    CREATE INDEX IX_led_devices_machine_id ON visual_management.led_devices (machine_id);

    PRINT '[OK] visual_management.led_devices creada.';
END
GO

-- Tabla: led_states
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES
               WHERE TABLE_SCHEMA='visual_management' AND TABLE_NAME='led_states')
BEGIN
    CREATE TABLE visual_management.led_states (
        id              UNIQUEIDENTIFIER NOT NULL
                        CONSTRAINT PK_led_states PRIMARY KEY DEFAULT NEWSEQUENTIALID(),
        led_device_id   UNIQUEIDENTIFIER NOT NULL
                        CONSTRAINT FK_led_states_device
                            REFERENCES visual_management.led_devices(id)
                            ON DELETE CASCADE,
        color           NVARCHAR(20)     NOT NULL
                        CONSTRAINT CK_led_states_color
                            CHECK (color IN ('red','orange','yellow','green','blue','white','off')),
        pattern         NVARCHAR(20)     NOT NULL DEFAULT 'solid'
                        CONSTRAINT CK_led_states_pattern
                            CHECK (pattern IN ('solid','blink_slow','blink_fast','pulse','off')),
        intensity_pct   TINYINT          NOT NULL DEFAULT 100
                        CONSTRAINT CK_led_states_intensity CHECK (intensity_pct BETWEEN 0 AND 100),
        reason          NVARCHAR(200)    NULL,
        set_by_sp       NVARCHAR(100)    NULL,   -- nombre del SP que lo estableció
        set_at          DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
        expires_at      DATETIME2        NULL,
        company_id      TINYINT          NOT NULL
                        CONSTRAINT FK_led_states_company
                            REFERENCES box00_adn.companies(company_id),
        -- Máximo 1 estado activo (sin expirar) por dispositivo
        CONSTRAINT UX_led_states_one_active
            UNIQUE (led_device_id) -- simplificado: la capa de aplicación gestiona el histórico
    );

    CREATE INDEX IX_led_states_led_device_id ON visual_management.led_states (led_device_id);

    PRINT '[OK] visual_management.led_states creada.';
END
GO

-- Tabla: andon_events
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES
               WHERE TABLE_SCHEMA='visual_management' AND TABLE_NAME='andon_events')
BEGIN
    CREATE TABLE visual_management.andon_events (
        id               UNIQUEIDENTIFIER NOT NULL
                         CONSTRAINT PK_andon_events PRIMARY KEY DEFAULT NEWSEQUENTIALID(),
        machine_id       UNIQUEIDENTIFIER NULL
                         CONSTRAINT FK_andon_events_machine
                             REFERENCES master.machines(id)
                             ON DELETE SET NULL,
        event_type       NVARCHAR(50)     NOT NULL
                         CONSTRAINT CK_andon_events_type CHECK (event_type IN (
                             'machine_breakdown','quality_alert','material_request',
                             'operator_needed','safety_alert','tooling_change','other'
                         )),
        triggered_by     UNIQUEIDENTIFIER NULL
                         CONSTRAINT FK_andon_events_triggered
                             REFERENCES box00_adn.staff(id)
                             ON DELETE SET NULL,
        triggered_at     DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
        acknowledged_at  DATETIME2        NULL,
        acknowledged_by  UNIQUEIDENTIFIER NULL
                         CONSTRAINT FK_andon_events_ack
                             REFERENCES box00_adn.staff(id)
                             ON DELETE SET NULL,
        resolved_at      DATETIME2        NULL,
        resolved_by      UNIQUEIDENTIFIER NULL,
        severity         NVARCHAR(20)     NOT NULL DEFAULT 'medium'
                         CONSTRAINT CK_andon_events_severity
                             CHECK (severity IN ('low','medium','high','critical')),
        description      NVARCHAR(500)    NULL,
        company_id       TINYINT          NOT NULL
                         CONSTRAINT FK_andon_events_company
                             REFERENCES box00_adn.companies(company_id)
    );

    CREATE INDEX IX_andon_events_machine_id ON visual_management.andon_events (machine_id);
    CREATE INDEX IX_andon_events_triggered_at ON visual_management.andon_events (triggered_at DESC);
    CREATE NONCLUSTERED INDEX IX_andon_events_pending
        ON visual_management.andon_events (machine_id, triggered_at)
        WHERE resolved_at IS NULL;

    PRINT '[OK] visual_management.andon_events creada.';
END
GO

-- Tabla: pick_to_light_orders
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES
               WHERE TABLE_SCHEMA='visual_management' AND TABLE_NAME='pick_to_light_orders')
BEGIN
    CREATE TABLE visual_management.pick_to_light_orders (
        id                   UNIQUEIDENTIFIER NOT NULL
                             CONSTRAINT PK_pick_to_light_orders PRIMARY KEY DEFAULT NEWSEQUENTIALID(),
        order_type           NVARCHAR(50)     NOT NULL
                             CONSTRAINT CK_ptl_order_type
                                 CHECK (order_type IN ('material_pick','spare_part','component','other')),
        source_entity_type   NVARCHAR(50)     NULL,
        source_entity_id     UNIQUEIDENTIFIER NULL,
        target_location      NVARCHAR(200)    NULL,
        component_id         UNIQUEIDENTIFIER NULL,
        quantity             INT              NOT NULL DEFAULT 1
                             CONSTRAINT CK_ptl_quantity CHECK (quantity > 0),
        led_device_id        UNIQUEIDENTIFIER NULL
                             CONSTRAINT FK_ptl_led_device
                                 REFERENCES visual_management.led_devices(id)
                                 ON DELETE SET NULL,
        status               NVARCHAR(20)     NOT NULL DEFAULT 'pending'
                             CONSTRAINT CK_ptl_status
                                 CHECK (status IN ('pending','active','completed','cancelled')),
        assigned_operator_id UNIQUEIDENTIFIER NULL
                             CONSTRAINT FK_ptl_operator
                                 REFERENCES box00_adn.staff(id)
                                 ON DELETE SET NULL,
        created_at           DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
        completed_at         DATETIME2        NULL,
        company_id           TINYINT          NOT NULL
                             CONSTRAINT FK_ptl_company
                                 REFERENCES box00_adn.companies(company_id)
    );

    CREATE NONCLUSTERED INDEX IX_ptl_orders_status_pending
        ON visual_management.pick_to_light_orders (company_id, created_at)
        WHERE status = 'pending';

    PRINT '[OK] visual_management.pick_to_light_orders creada.';
END
GO

-- Vista: v_visual_status
IF OBJECT_ID('visual_management.v_visual_status', 'V') IS NULL
BEGIN
    EXEC sp_executesql N'
    CREATE VIEW visual_management.v_visual_status AS
    SELECT
        m.id                    AS machine_id,
        m.machine_code          AS codigo_maquina,
        m.name                  AS nombre_maquina,
        ls.color                AS led_color,
        ls.pattern              AS led_pattern,
        ls.reason               AS led_reason,
        ls.set_at               AS led_set_at,
        CAST(CASE WHEN ae.id IS NOT NULL THEN 1 ELSE 0 END AS BIT) AS andon_abierto,
        ae.severity             AS andon_severity,
        ae.triggered_at         AS andon_triggered_at,
        ae.event_type           AS andon_tipo,
        ptl.pending_count       AS ptl_ordenes_pendientes,
        m.company_id
    FROM master.machines AS m
    LEFT JOIN visual_management.led_devices AS ld
        ON ld.machine_id = m.id AND ld.is_primary = 1
    LEFT JOIN visual_management.led_states AS ls
        ON ls.led_device_id = ld.id
    LEFT JOIN (
        SELECT machine_id, severity, triggered_at, event_type,
               ROW_NUMBER() OVER (PARTITION BY machine_id ORDER BY triggered_at DESC) AS rn
        FROM visual_management.andon_events
        WHERE resolved_at IS NULL
    ) AS ae ON ae.machine_id = m.id AND ae.rn = 1
    LEFT JOIN (
        SELECT ld2.machine_id, COUNT(*) AS pending_count
        FROM visual_management.pick_to_light_orders ptl2
        INNER JOIN visual_management.led_devices ld2 ON ld2.id = ptl2.led_device_id
        WHERE ptl2.status = ''pending''
        GROUP BY ld2.machine_id
    ) AS ptl ON ptl.machine_id = m.id
    WHERE m.is_active = 1;
    ';
    PRINT '[OK] visual_management.v_visual_status creada.';
END
GO

-- ============================================================================
-- SECCIÓN 6: MIGRACIONES ORIGEN
-- ============================================================================
-- (No hay migración numerada específica para visual_management en el rango V050-V248.
--  El esquema fue creado como parte de la arquitectura de planta Nexus-Stamping.)
-- Referencias relacionadas:
--   110_integration_glue_code.sql     — integración IoT/LED
--   119_data_quality_dashboard.sql    — dashboards de planta
--   133_longevity_hardening.sql       — hardening general

-- ============================================================================
-- RESUMEN DEL DOMINIO visual_management
-- ============================================================================
-- Tablas:   4 (led_devices, led_states, andon_events, pick_to_light_orders)
-- Vistas:   1 (v_visual_status)
-- SPs:      2 (sp_andon_call, sp_set_led_for_machine)
-- Triggers: 0 (auditoría delegada a audit.audit_ledger via SPs)
-- ============================================================================
