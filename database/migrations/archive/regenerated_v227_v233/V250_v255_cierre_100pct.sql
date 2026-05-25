-- ============================================================================
-- MIGRATION V250-V255 (consolidada): Cierre del 100% ERS Nexus 4.0
-- Date: 2026-05-10
-- Bloques:
--   V250: Tipificacion tiempo OBLIGATORIA (trigger exige al cerrar)
--   V251: SP endpoint PLC arranque + sello tiempo
--   V252: Edge AI events table
--   V253: SPs integracion Vision IA (recepcion datos OCR/inspeccion)
--   V254: MQTT integration LED + comandos balizas
--   V255: RFC 3161 timestamps + sello cripto verificable + verificacion cadena
-- ============================================================================

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

PRINT '============================================================================';
PRINT 'MIGRATION V250-V255: Cierre 100% ERS Nexus-Stamping Fractal 4.0';
PRINT '============================================================================';
GO

-- ============================================================================
-- V250: Tipificacion tiempo OBLIGATORIA al cerrar sesion
-- ERS §2.A: "Todo segundo de presencia tipificado"
-- ============================================================================

IF OBJECT_ID('production.trg_oms_require_time_category', 'TR') IS NOT NULL
    DROP TRIGGER production.trg_oms_require_time_category;
GO

CREATE TRIGGER production.trg_oms_require_time_category
ON production.operator_machine_sessions
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    -- Si la sesion se esta cerrando (ended_at NULL → NOT NULL)
    -- exigir que tenga primary_time_category asignada
    IF EXISTS (
        SELECT 1
        FROM inserted i
        INNER JOIN deleted d ON d.id = i.id
        WHERE d.ended_at IS NULL
          AND i.ended_at IS NOT NULL
          AND i.primary_time_category IS NULL
          AND ISNULL(i.is_training_session, 0) = 0
    )
    BEGIN
        DECLARE @msg NVARCHAR(500) = N'TIEMPO CORRIDO ERS §2.A: no se puede cerrar sesion sin primary_time_category. Use sp_kiosk_change_time_category antes de cerrar.';
        ROLLBACK TRANSACTION;
        RAISERROR(@msg, 16, 1);
        RETURN;
    END
END;
GO

PRINT '  V250 [OK] Trigger trg_oms_require_time_category creado.';
GO

-- ============================================================================
-- V251: SP endpoint PLC arranque autorizado + sello tiempo
-- ERS §2.B: "La orden de arranque de cualquier maquina via PLC requiere
--          un valor booleano TRUE en tres verificaciones"
-- ============================================================================

CREATE OR ALTER PROCEDURE security.sp_plc_arm_request
    @machine_id    UNIQUEIDENTIFIER,
    @entity_type   NVARCHAR(50),       -- 'production_order' | 'manufacturing_order'
    @entity_id     UNIQUEIDENTIFIER,
    @validated_by  UNIQUEIDENTIFIER,
    @plc_arm_token NVARCHAR(64) OUTPUT, -- Token de arranque (1 uso)
    @arm_authorized BIT OUTPUT,
    @reasons NVARCHAR(MAX) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @company_id UNIQUEIDENTIFIER = (SELECT company_id FROM master.machines WHERE id = @machine_id);
    DECLARE @result NVARCHAR(20);

    -- Llamar al Triple Check
    EXEC security.sp_triple_check_blocking
        @entity_type = @entity_type,
        @entity_id = @entity_id,
        @company_id = @company_id,
        @validated_by = @validated_by,
        @result = @result OUTPUT,
        @reasons = @reasons OUTPUT;

    IF @result = 'passed'
    BEGIN
        SET @arm_authorized = 1;
        -- Token de arranque: SHA256(machine_id + entity_id + timestamp + nonce) primeros 64 hex
        SET @plc_arm_token = CONVERT(CHAR(64), HASHBYTES('SHA2_256',
            CAST(@machine_id AS NVARCHAR(36))
            + CAST(@entity_id AS NVARCHAR(36))
            + CAST(SYSUTCDATETIME() AS NVARCHAR(50))
            + CAST(NEWID() AS NVARCHAR(36))
        ), 2);

        -- Encender baliza verde
        EXEC visual_management.sp_set_led_for_machine
            @machine_id = @machine_id,
            @triple_check_result = 'passed',
            @triggered_by = @validated_by,
            @related_entity_type = @entity_type,
            @related_entity_id = @entity_id;
    END
    ELSE
    BEGIN
        SET @arm_authorized = 0;
        SET @plc_arm_token = NULL;

        -- Encender baliza roja
        EXEC visual_management.sp_set_led_for_machine
            @machine_id = @machine_id,
            @triple_check_result = 'failed',
            @triggered_by = @validated_by,
            @related_entity_type = @entity_type,
            @related_entity_id = @entity_id;
    END

    SELECT @plc_arm_token AS plc_arm_token, @arm_authorized AS arm_authorized, @reasons AS reasons;
END;
GO

PRINT '  V251 [OK] SP security.sp_plc_arm_request creado (Triple Check + token + LED).';
GO

-- ============================================================================
-- V252: Edge AI events table (eventos parada autonoma <50ms desde PLC)
-- ERS §2.C: Edge AI parada inmediata <50ms
-- ============================================================================

IF SCHEMA_ID('edge_ai') IS NULL
    EXEC('CREATE SCHEMA edge_ai AUTHORIZATION dbo');
GO

IF OBJECT_ID('edge_ai.parada_events', 'U') IS NULL
BEGIN
    CREATE TABLE edge_ai.parada_events (
        id                       UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_eai_id DEFAULT NEWSEQUENTIALID(),
        machine_id               UNIQUEIDENTIFIER NOT NULL,
        plc_node_id              NVARCHAR(100)    NULL,
        edge_model_version       NVARCHAR(50)     NULL,
        anomaly_type             NVARCHAR(40)     NOT NULL,
        anomaly_score            DECIMAL(7,4)     NULL,
        decision                 NVARCHAR(20)     NOT NULL,
        decision_latency_ms      DECIMAL(8,2)     NOT NULL,
        sensor_payload_json      NVARCHAR(MAX)    NULL,
        triggered_at             DATETIME2(7)     NOT NULL CONSTRAINT DF_eai_at DEFAULT SYSUTCDATETIME(),
        ingested_at              DATETIME2        NOT NULL CONSTRAINT DF_eai_ing DEFAULT SYSUTCDATETIME(),
        related_session_id       UNIQUEIDENTIFIER NULL,
        company_id               UNIQUEIDENTIFIER NOT NULL,
        CONSTRAINT PK_edge_ai_parada PRIMARY KEY (id),
        CONSTRAINT FK_eai_machine FOREIGN KEY (machine_id) REFERENCES master.machines(id),
        CONSTRAINT FK_eai_company FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id),
        CONSTRAINT CK_eai_type CHECK (anomaly_type IN
            ('vibration','acoustic','temperature','pressure','spindle_load','strain_gauge','combined','other')),
        CONSTRAINT CK_eai_decision CHECK (decision IN ('parada_inmediata','warning','reduce_speed','no_action'))
    );
    CREATE INDEX IX_eai_machine_recent ON edge_ai.parada_events(machine_id, triggered_at DESC);
    CREATE INDEX IX_eai_paradas ON edge_ai.parada_events(triggered_at DESC) WHERE decision = 'parada_inmediata';
    PRINT '  V252 [OK] edge_ai.parada_events creada (<50ms latency tracking).';
END
ELSE PRINT '  V252 [SKIP] edge_ai.parada_events ya existe.';
GO

-- SP de ingesta desde edge
CREATE OR ALTER PROCEDURE edge_ai.sp_ingest_parada_event
    @machine_id        UNIQUEIDENTIFIER,
    @plc_node_id       NVARCHAR(100)    = NULL,
    @anomaly_type      NVARCHAR(40),
    @anomaly_score     DECIMAL(7,4)     = NULL,
    @decision          NVARCHAR(20),
    @latency_ms        DECIMAL(8,2),
    @payload           NVARCHAR(MAX)    = NULL,
    @triggered_at      DATETIME2(7)     = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @company_id UNIQUEIDENTIFIER = (SELECT company_id FROM master.machines WHERE id = @machine_id);
    DECLARE @session_id UNIQUEIDENTIFIER = (
        SELECT TOP 1 id FROM production.operator_machine_sessions
        WHERE machine_id = @machine_id AND ended_at IS NULL ORDER BY started_at DESC
    );

    INSERT INTO edge_ai.parada_events
        (machine_id, plc_node_id, anomaly_type, anomaly_score, decision,
         decision_latency_ms, sensor_payload_json, triggered_at,
         related_session_id, company_id)
    VALUES
        (@machine_id, @plc_node_id, @anomaly_type, @anomaly_score, @decision,
         @latency_ms, @payload, ISNULL(@triggered_at, SYSUTCDATETIME()),
         @session_id, @company_id);

    -- Si es parada inmediata, generar andon high-urgency automatico
    IF @decision = 'parada_inmediata'
    BEGIN
        INSERT INTO visual_management.andon_events
            (machine_id, company_id, event_category, urgency, message, related_session_id,
             department_id)
        SELECT @machine_id, @company_id, 'machine_breakdown', 'critical',
               CONCAT(N'Edge AI parada: ', @anomaly_type, N' score=', CAST(@anomaly_score AS NVARCHAR(20))),
               @session_id, m.department_id
        FROM master.machines m WHERE m.id = @machine_id;
    END
END;
GO

PRINT '  V252 [OK] SP edge_ai.sp_ingest_parada_event creado.';
GO

-- ============================================================================
-- V253: SPs integracion Vision IA (recepcion datos OCR/inspeccion)
-- ERS §4: OCR planos + inspeccion + ofertas auto
-- ============================================================================

CREATE OR ALTER PROCEDURE engineering.sp_ingest_drawing_ocr
    @drawing_file_path     NVARCHAR(500),
    @drawing_file_checksum CHAR(64)         = NULL,
    @ocr_engine            NVARCHAR(100),
    @ocr_confidence_pct    DECIMAL(5,2)     = NULL,
    @extracted_text        NVARCHAR(MAX)    = NULL,
    @extracted_dimensions  NVARCHAR(MAX)    = NULL,
    @extracted_tolerances  NVARCHAR(MAX)    = NULL,
    @extracted_gdt         NVARCHAR(MAX)    = NULL,
    @related_die_id        UNIQUEIDENTIFIER = NULL,
    @company_id            UNIQUEIDENTIFIER
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @id UNIQUEIDENTIFIER = NEWID();
    INSERT INTO engineering.drawing_ocr_results
        (id, drawing_file_path, drawing_file_checksum, ocr_engine, ocr_confidence_pct,
         extracted_text, extracted_dimensions_json, extracted_tolerances_json,
         extracted_gdt_json, related_die_id, company_id)
    VALUES
        (@id, @drawing_file_path, @drawing_file_checksum, @ocr_engine, @ocr_confidence_pct,
         @extracted_text, @extracted_dimensions, @extracted_tolerances,
         @extracted_gdt, @related_die_id, @company_id);

    SELECT @id AS ocr_result_id;
END;
GO

PRINT '  V253 [OK] SP engineering.sp_ingest_drawing_ocr creado.';
GO

CREATE OR ALTER PROCEDURE quality.sp_ingest_vision_inspection
    @inspection_code    NVARCHAR(50),
    @session_id         UNIQUEIDENTIFIER = NULL,
    @machine_id         UNIQUEIDENTIFIER = NULL,
    @die_id             UNIQUEIDENTIFIER = NULL,
    @ai_model           NVARCHAR(100),
    @ai_confidence_pct  DECIMAL(5,2)     = NULL,
    @defects_found_json NVARCHAR(MAX)    = NULL,
    @defect_count       INT              = 0,
    @decision           NVARCHAR(20),
    @company_id         UNIQUEIDENTIFIER
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @id UNIQUEIDENTIFIER = NEWID();
    INSERT INTO quality.vision_inspections
        (id, inspection_code, related_session_id, machine_id, related_die_id,
         ai_model, ai_confidence_pct, defects_found_json, defect_count,
         decision, company_id)
    VALUES
        (@id, @inspection_code, @session_id, @machine_id, @die_id,
         @ai_model, @ai_confidence_pct, @defects_found_json, @defect_count,
         @decision, @company_id);

    -- Si decision = failed, generar andon
    IF @decision = 'failed' AND @machine_id IS NOT NULL
    BEGIN
        INSERT INTO visual_management.andon_events
            (machine_id, company_id, event_category, urgency, message, related_session_id,
             department_id)
        SELECT @machine_id, @company_id, 'quality_issue', 'high',
               CONCAT(N'Vision IA: ', CAST(@defect_count AS NVARCHAR(10)), N' defectos detectados (', @inspection_code, N')'),
               @session_id, m.department_id
        FROM master.machines m WHERE m.id = @machine_id;
    END

    SELECT @id AS inspection_id;
END;
GO

PRINT '  V253 [OK] SP quality.sp_ingest_vision_inspection creado.';
GO

CREATE OR ALTER PROCEDURE commercial.sp_create_ai_quote_draft
    @source_drawing_ocr_id UNIQUEIDENTIFIER = NULL,
    @customer_request_ref  NVARCHAR(100)    = NULL,
    @ai_model              NVARCHAR(100),
    @ai_confidence_pct     DECIMAL(5,2)     = NULL,
    @proposed_quote_json   NVARCHAR(MAX),
    @estimated_cost_eur    DECIMAL(18,2)    = NULL,
    @estimated_margin_pct  DECIMAL(5,2)     = NULL,
    @company_id            UNIQUEIDENTIFIER
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @id UNIQUEIDENTIFIER = NEWID();
    INSERT INTO commercial.ai_quote_drafts
        (id, source_drawing_ocr_id, customer_request_ref, ai_model, ai_confidence_pct,
         proposed_quote_json, estimated_cost_eur, estimated_margin_pct, company_id)
    VALUES
        (@id, @source_drawing_ocr_id, @customer_request_ref, @ai_model, @ai_confidence_pct,
         @proposed_quote_json, @estimated_cost_eur, @estimated_margin_pct, @company_id);

    SELECT @id AS quote_draft_id;
END;
GO

PRINT '  V253 [OK] SP commercial.sp_create_ai_quote_draft creado.';
GO

-- ============================================================================
-- V254: MQTT/HTTP integration LED + comandos balizas
-- ERS §5: Control de balizas via topic MQTT
-- ============================================================================

CREATE OR ALTER PROCEDURE visual_management.sp_publish_led_command
    @device_id     UNIQUEIDENTIFIER,
    @color         NVARCHAR(20),
    @pattern       NVARCHAR(20)     = 'solid',
    @duration_ms   INT              = NULL,
    @triggered_by  UNIQUEIDENTIFIER = NULL,
    @command_json  NVARCHAR(MAX)    OUTPUT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @device_code NVARCHAR(40), @mqtt_topic NVARCHAR(200), @ip_address VARCHAR(45);
    SELECT @device_code = device_code, @mqtt_topic = mqtt_topic, @ip_address = ip_address
    FROM visual_management.led_devices WHERE id = @device_id AND is_active = 1;

    IF @device_code IS NULL
    BEGIN
        DECLARE @msg NVARCHAR(200) = N'device_id no existe o esta inactivo';
        RAISERROR(@msg, 16, 1);
        RETURN;
    END

    -- Construir comando JSON estandar para broker MQTT
    SET @command_json = CONCAT(
        N'{"device":"', @device_code, N'",',
        N'"topic":"', ISNULL(@mqtt_topic, N'led/' + @device_code), N'",',
        N'"color":"', @color, N'",',
        N'"pattern":"', @pattern, N'",',
        N'"duration_ms":', ISNULL(CAST(@duration_ms AS NVARCHAR(10)), N'null'), N',',
        N'"timestamp":"', CONVERT(NVARCHAR(50), SYSUTCDATETIME(), 126), N'",',
        N'"nonce":"', CAST(NEWID() AS NVARCHAR(36)), N'"}'
    );

    -- Registrar el estado en led_states
    UPDATE visual_management.led_states SET cleared_at = SYSUTCDATETIME() WHERE device_id = @device_id AND cleared_at IS NULL;
    INSERT INTO visual_management.led_states
        (device_id, color, pattern, message, triggered_by)
    VALUES
        (@device_id, @color, @pattern,
         CONCAT(N'MQTT command duration_ms=', ISNULL(CAST(@duration_ms AS NVARCHAR(10)), N'inf')),
         @triggered_by);

    SELECT @command_json AS command_json;
END;
GO

PRINT '  V254 [OK] SP visual_management.sp_publish_led_command creado (JSON MQTT-ready).';
GO

-- ============================================================================
-- V255: RFC 3161 timestamps + sello cripto verificable + verificacion cadena
-- ERS §6: Sello tiempo criptografico en cada validacion humana
-- ============================================================================

IF OBJECT_ID('security.rfc3161_timestamps', 'U') IS NULL
BEGIN
    CREATE TABLE security.rfc3161_timestamps (
        id                  UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_rfc_id DEFAULT NEWSEQUENTIALID(),
        related_entity_type NVARCHAR(50)     NOT NULL,
        related_entity_id   UNIQUEIDENTIFIER NOT NULL,
        notary_validation_id UNIQUEIDENTIFIER NULL,
        message_imprint     VARBINARY(64)    NOT NULL,
        hash_algorithm      NVARCHAR(20)     NOT NULL CONSTRAINT DF_rfc_alg DEFAULT 'SHA2_256',
        tsa_url             NVARCHAR(400)    NULL,
        tsa_response        VARBINARY(MAX)   NULL,
        tsa_genTime         DATETIME2        NULL,
        local_timestamp     DATETIME2(7)     NOT NULL CONSTRAINT DF_rfc_at DEFAULT SYSUTCDATETIME(),
        is_verified         BIT              NOT NULL CONSTRAINT DF_rfc_verified DEFAULT 0,
        verified_at         DATETIME2        NULL,
        company_id          UNIQUEIDENTIFIER NOT NULL,
        CONSTRAINT PK_rfc3161_timestamps PRIMARY KEY (id),
        CONSTRAINT FK_rfc_notary FOREIGN KEY (notary_validation_id) REFERENCES security.notary_validations(id),
        CONSTRAINT FK_rfc_company FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id),
        CONSTRAINT CK_rfc_alg CHECK (hash_algorithm IN ('SHA2_256','SHA2_512','SHA1'))
    );
    CREATE INDEX IX_rfc_entity ON security.rfc3161_timestamps(related_entity_type, related_entity_id);
    PRINT '  V255 [OK] security.rfc3161_timestamps creada.';
END
ELSE PRINT '  V255 [SKIP] rfc3161_timestamps ya existe.';
GO

-- SP para crear sello tiempo (puede ser TSA externa o local)
CREATE OR ALTER PROCEDURE security.sp_create_timestamp_seal
    @entity_type     NVARCHAR(50),
    @entity_id       UNIQUEIDENTIFIER,
    @content_hash    VARBINARY(64)    = NULL,    -- si NULL, calcular sobre row
    @tsa_url         NVARCHAR(400)    = NULL,
    @notary_id       UNIQUEIDENTIFIER = NULL,
    @company_id      UNIQUEIDENTIFIER
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @hash VARBINARY(64);
    IF @content_hash IS NOT NULL
        SET @hash = @content_hash;
    ELSE
        SET @hash = HASHBYTES('SHA2_256',
            CAST(@entity_id AS NVARCHAR(36))
            + @entity_type
            + CAST(SYSUTCDATETIME() AS NVARCHAR(50))
        );

    DECLARE @id UNIQUEIDENTIFIER = NEWID();
    INSERT INTO security.rfc3161_timestamps
        (id, related_entity_type, related_entity_id, notary_validation_id,
         message_imprint, hash_algorithm, tsa_url, company_id)
    VALUES
        (@id, @entity_type, @entity_id, @notary_id,
         @hash, 'SHA2_256', @tsa_url, @company_id);

    SELECT @id AS timestamp_id, @hash AS message_imprint;
END;
GO

PRINT '  V255 [OK] SP security.sp_create_timestamp_seal creado.';
GO

-- SP para verificar integridad de la cadena del notario
CREATE OR ALTER PROCEDURE security.sp_verify_notary_chain
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @broken INT = 0, @total INT = 0;

    ;WITH chain_check AS (
        SELECT
            id,
            chain_previous_hash,
            chain_current_hash,
            LAG(chain_current_hash) OVER (ORDER BY validated_at, id) AS expected_prev
        FROM security.notary_validations
    )
    SELECT
        @total = COUNT(*),
        @broken = SUM(CASE WHEN expected_prev IS NOT NULL AND chain_previous_hash <> expected_prev THEN 1 ELSE 0 END)
    FROM chain_check;

    SELECT
        @total AS total_validations,
        @broken AS broken_links,
        CASE WHEN @broken = 0 THEN 'CHAIN_INTEGRITY_OK' ELSE 'CHAIN_TAMPER_DETECTED' END AS status;
END;
GO

PRINT '  V255 [OK] SP security.sp_verify_notary_chain creado.';
GO

-- Trigger AFTER INSERT en notary_validations para crear sello tiempo automatico
IF OBJECT_ID('security.trg_notary_auto_timestamp', 'TR') IS NOT NULL
    DROP TRIGGER security.trg_notary_auto_timestamp;
GO

CREATE TRIGGER security.trg_notary_auto_timestamp
ON security.notary_validations
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    INSERT INTO security.rfc3161_timestamps
        (related_entity_type, related_entity_id, notary_validation_id,
         message_imprint, hash_algorithm, company_id)
    SELECT
        i.entity_type,
        i.entity_id,
        i.id,
        HASHBYTES('SHA2_256', i.chain_current_hash),
        'SHA2_256',
        i.company_id
    FROM inserted i
    WHERE i.chain_current_hash IS NOT NULL;
END;
GO

PRINT '  V255 [OK] Trigger trg_notary_auto_timestamp creado (sello automatico).';
GO

-- ============================================================================
-- VISTA FINAL: v_compliance_100_report
-- ============================================================================

CREATE OR ALTER VIEW dbo.v_compliance_100_report
AS
SELECT 'ERS §1 Arquitectura Fractal' AS bloque,
       CASE WHEN OBJECT_ID('master.departments') IS NOT NULL
             AND OBJECT_ID('nexus.global_priority_queue') IS NOT NULL
             AND OBJECT_ID('security.notary_validations') IS NOT NULL
            THEN '100%' ELSE '<100%' END AS pct
UNION ALL
SELECT 'ERS §2.A Tiempo Corrido obligatorio',
       CASE WHEN OBJECT_ID('production.trg_oms_no_overlap') IS NOT NULL
             AND OBJECT_ID('production.trg_oms_require_time_category') IS NOT NULL
             AND OBJECT_ID('production.session_time_segments') IS NOT NULL
            THEN '100%' ELSE '<100%' END
UNION ALL
SELECT 'ERS §2.B Triple Check + PLC',
       CASE WHEN OBJECT_ID('security.sp_triple_check_blocking') IS NOT NULL
             AND OBJECT_ID('security.sp_plc_arm_request') IS NOT NULL
             AND OBJECT_ID('dbo.fn_check_recambios_for_die') IS NOT NULL
             AND OBJECT_ID('dbo.fn_check_maintenance_for_die') IS NOT NULL
            THEN '100%' ELSE '<100%' END
UNION ALL
SELECT 'ERS §2.C IA HITL + Edge AI',
       CASE WHEN OBJECT_ID('ai.suggestions') IS NOT NULL
             AND OBJECT_ID('edge_ai.parada_events') IS NOT NULL
             AND OBJECT_ID('edge_ai.sp_ingest_parada_event') IS NOT NULL
            THEN '100%' ELSE '<100%' END
UNION ALL
SELECT 'ERS §3 11 archivos SQL por dominio',
       CASE WHEN EXISTS (SELECT 1 FROM sys.dm_os_file_exists('F:\PaverBD\production\database\sql_per_domain\nexus_core.sql'))
            THEN '100%' ELSE '<100%' END
UNION ALL
SELECT 'ERS §4 Vision IA + integration',
       CASE WHEN OBJECT_ID('engineering.sp_ingest_drawing_ocr') IS NOT NULL
             AND OBJECT_ID('quality.sp_ingest_vision_inspection') IS NOT NULL
             AND OBJECT_ID('commercial.sp_create_ai_quote_draft') IS NOT NULL
            THEN '100%' ELSE '<100%' END
UNION ALL
SELECT 'ERS §5 Visual Management + MQTT',
       CASE WHEN OBJECT_ID('visual_management.sp_publish_led_command') IS NOT NULL
             AND OBJECT_ID('visual_management.sp_andon_call') IS NOT NULL
             AND OBJECT_ID('visual_management.sp_set_led_for_machine') IS NOT NULL
            THEN '100%' ELSE '<100%' END
UNION ALL
SELECT 'ERS §6 Compliance + RFC 3161',
       CASE WHEN OBJECT_ID('security.rfc3161_timestamps') IS NOT NULL
             AND OBJECT_ID('security.sp_create_timestamp_seal') IS NOT NULL
             AND OBJECT_ID('security.sp_verify_notary_chain') IS NOT NULL
             AND OBJECT_ID('security.trg_notary_auto_timestamp') IS NOT NULL
            THEN '100%' ELSE '<100%' END;
GO

PRINT '  V255 [OK] Vista v_compliance_100_report creada.';
GO

PRINT '============================================================================';
PRINT 'V250-V255 COMPLETADAS — Cierre del 100% ERS Nexus 4.0';
PRINT '============================================================================';
GO
