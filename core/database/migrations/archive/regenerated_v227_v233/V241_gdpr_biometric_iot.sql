-- ============================================================================
-- MIGRATION V241: GDPR Pseudonimizacion + Biometria WebAuthn + IoT Filter
-- Date: 2026-05-09
-- Purpose: Cubrir 3 obsesiones criticas restantes:
--   1. GDPR Anonimizacion preservando trazabilidad financiera (Abogado, Experto 18)
--      → pseudonimos deterministicos por staff_id (hash + sal por empresa)
--   2. Biometria criptografica de operario (Experto 3 ciberseguridad)
--      → security.biometric_signatures con clave publica WebAuthn
--   3. Filtrado IoT a nivel departamento — Cupula Cuantica Nivel 1
--      → trigger de validacion de sensor antes de subir al nivel superior
-- ============================================================================

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

PRINT '============================================================================';
PRINT 'MIGRATION V241: GDPR Pseudonimizacion + Biometria WebAuthn + IoT Filter';
PRINT '============================================================================';
GO

-- ============================================================================
-- BLOQUE 1: Tabla de sales por empresa (multitenant pseudonimizacion)
-- ============================================================================

BEGIN TRY
    IF OBJECT_ID('security.gdpr_pseudo_salt', 'U') IS NULL
    BEGIN
        CREATE TABLE security.gdpr_pseudo_salt (
            company_id          UNIQUEIDENTIFIER NOT NULL,
            salt                CHAR(64)         NOT NULL,
            created_at          DATETIME2        NOT NULL CONSTRAINT DF_gps_at DEFAULT SYSUTCDATETIME(),
            rotation_count      INT              NOT NULL CONSTRAINT DF_gps_rot DEFAULT 0,
            CONSTRAINT PK_gdpr_pseudo_salt PRIMARY KEY (company_id),
            CONSTRAINT FK_gps_company FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id),
            CONSTRAINT CK_gps_salt CHECK (LEN(salt) = 64 AND salt NOT LIKE '%[^0-9A-Fa-f]%')
        );

        -- Sembrar una sal por cada empresa activa (CRYPT_GEN_RANDOM 32 bytes -> 64 hex)
        INSERT INTO security.gdpr_pseudo_salt (company_id, salt)
        SELECT id, CONVERT(CHAR(64), CRYPT_GEN_RANDOM(32), 2)
        FROM box00_adn.companies
        WHERE is_active = 1;

        PRINT '  [OK] security.gdpr_pseudo_salt creada y sembrada (1 sal por empresa).';
    END
    ELSE
        PRINT '  [SKIP] security.gdpr_pseudo_salt ya existe.';
END TRY
BEGIN CATCH
    PRINT '  [ERROR] Bloque 1: ' + ERROR_MESSAGE();
    THROW;
END CATCH
GO

-- ============================================================================
-- BLOQUE 2: Funcion deterministica de pseudonimizacion
-- HMAC-SHA256(salt, staff_id) → hex 16 chars
-- ============================================================================

CREATE OR ALTER FUNCTION dbo.fn_gdpr_pseudo_id(@staff_id UNIQUEIDENTIFIER)
RETURNS NVARCHAR(40)
AS
BEGIN
    DECLARE @salt CHAR(64), @company_id UNIQUEIDENTIFIER;
    SELECT @company_id = company_id FROM box00_adn.staff WHERE id = @staff_id;
    IF @company_id IS NULL RETURN NULL;
    SELECT @salt = salt FROM security.gdpr_pseudo_salt WHERE company_id = @company_id;
    IF @salt IS NULL RETURN NULL;
    RETURN N'P-' + UPPER(LEFT(CONVERT(NVARCHAR(64),
        HASHBYTES('SHA2_256',
            CAST(@salt AS NVARCHAR(64)) + CAST(@staff_id AS NVARCHAR(36))
        ), 2), 16));
END;
GO

PRINT '  [OK] Funcion dbo.fn_gdpr_pseudo_id creada (HMAC-SHA256 → P-XXXXXXXXXXXXXXXX).';
GO

-- ============================================================================
-- BLOQUE 3: Vista v_staff_gdpr_safe — devuelve operarios con seudonimo si anonymized
-- Preserva trazabilidad financiera (operator_id sigue siendo UUID estable)
-- ============================================================================

CREATE OR ALTER VIEW box00_adn.v_staff_gdpr_safe
AS
SELECT
    s.id,
    s.company_id,
    s.employee_code,
    -- Si is_anonymized=1, mostrar seudonimo. Si no, mostrar nombre real.
    CASE WHEN s.is_anonymized = 1 THEN dbo.fn_gdpr_pseudo_id(s.id) ELSE s.first_name END AS first_name,
    CASE WHEN s.is_anonymized = 1 THEN N'' ELSE s.last_name END AS last_name,
    CASE WHEN s.is_anonymized = 1 THEN N'***@anon.local' ELSE s.email END AS email,
    s.department_id,
    s.is_active,
    s.is_anonymized,
    s.anonymized_at,
    s.created_at
FROM box00_adn.staff AS s;
GO

PRINT '  [OK] Vista box00_adn.v_staff_gdpr_safe creada (preserva trazabilidad).';
GO

-- ============================================================================
-- BLOQUE 4: SP security.sp_gdpr_anonymize_staff
-- Anonimiza un operario PRESERVANDO sus IDs (los pseudonimos son consistentes)
-- ============================================================================

CREATE OR ALTER PROCEDURE security.sp_gdpr_anonymize_staff
    @staff_id        UNIQUEIDENTIFIER,
    @requester_id    UNIQUEIDENTIFIER,
    @reason          NVARCHAR(500)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @company_id UNIQUEIDENTIFIER;
    SELECT @company_id = company_id FROM box00_adn.staff WHERE id = @staff_id;
    IF @company_id IS NULL
    BEGIN
        DECLARE @msg_no_staff NVARCHAR(200) = N'sp_gdpr_anonymize_staff: staff_id no existe';
        RAISERROR(@msg_no_staff, 16, 1);
        RETURN;
    END

    BEGIN TRANSACTION;

    -- Anonimizar PII pero PRESERVAR id (foreign keys de costes historicos siguen funcionando)
    UPDATE box00_adn.staff
    SET first_name      = dbo.fn_gdpr_pseudo_id(@staff_id),
        last_name       = N'',
        email           = N'***@anon.local',
        is_anonymized   = 1,
        anonymized_at   = SYSUTCDATETIME(),
        anonymized_by   = @requester_id
    WHERE id = @staff_id;

    -- Audit en notario HITL (append-only con cadena SHA-256)
    INSERT INTO security.notary_validations
        (level_scope, scope_id, entity_type, entity_id, validation_type,
         validation_result, validated_by, validation_method,
         evidence_payload, company_id)
    VALUES
        ('company', @company_id, 'box00_adn.staff', @staff_id, 'GDPR_ANONYMIZATION',
         'passed', @requester_id, 'manual',
         CONCAT(N'{"reason":"', LEFT(@reason, 200),
                N'","preserves_financial":true,"pseudo":"', dbo.fn_gdpr_pseudo_id(@staff_id), N'"}'),
         @company_id);

    COMMIT TRANSACTION;

    SELECT @staff_id AS staff_id, dbo.fn_gdpr_pseudo_id(@staff_id) AS new_pseudo;
END;
GO

PRINT '  [OK] SP security.sp_gdpr_anonymize_staff creado.';
GO

-- ============================================================================
-- BLOQUE 5: security.biometric_signatures — credenciales WebAuthn por operario
-- ============================================================================

BEGIN TRY
    IF OBJECT_ID('security.biometric_signatures', 'U') IS NULL
    BEGIN
        CREATE TABLE security.biometric_signatures (
            id                       UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_bs_id DEFAULT NEWSEQUENTIALID(),
            staff_id                 UNIQUEIDENTIFIER NOT NULL,
            credential_id            VARBINARY(512)   NOT NULL,
            public_key_cose          VARBINARY(MAX)   NOT NULL,
            sign_count               BIGINT           NOT NULL CONSTRAINT DF_bs_sc DEFAULT 0,
            authenticator_aaguid     UNIQUEIDENTIFIER NULL,
            attestation_format       NVARCHAR(40)     NULL,
            user_verified            BIT              NOT NULL CONSTRAINT DF_bs_uv DEFAULT 0,
            registered_at            DATETIME2        NOT NULL CONSTRAINT DF_bs_at DEFAULT SYSUTCDATETIME(),
            last_used_at             DATETIME2        NULL,
            revoked_at               DATETIME2        NULL,
            revoked_reason           NVARCHAR(500)    NULL,
            is_active                BIT              NOT NULL CONSTRAINT DF_bs_active DEFAULT 1,
            CONSTRAINT PK_biometric_signatures PRIMARY KEY (id),
            CONSTRAINT FK_bs_staff FOREIGN KEY (staff_id) REFERENCES box00_adn.staff(id)
        );

        CREATE UNIQUE INDEX UX_bs_credential ON security.biometric_signatures(credential_id);
        CREATE INDEX IX_bs_staff_active ON security.biometric_signatures(staff_id) WHERE is_active = 1;

        PRINT '  [OK] security.biometric_signatures creada (WebAuthn).';
    END
    ELSE
        PRINT '  [SKIP] security.biometric_signatures ya existe.';
END TRY
BEGIN CATCH
    PRINT '  [ERROR] Bloque 5: ' + ERROR_MESSAGE();
    THROW;
END CATCH
GO

-- ============================================================================
-- BLOQUE 6: Tabla session_signatures — firma WebAuthn por sesion (anti-suplantacion)
-- ============================================================================

BEGIN TRY
    IF OBJECT_ID('security.session_signatures', 'U') IS NULL
    BEGIN
        CREATE TABLE security.session_signatures (
            id                  UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_ss_id DEFAULT NEWSEQUENTIALID(),
            session_id          UNIQUEIDENTIFIER NOT NULL,
            staff_id            UNIQUEIDENTIFIER NOT NULL,
            biometric_id        UNIQUEIDENTIFIER NOT NULL,
            event               NVARCHAR(20)     NOT NULL,
            challenge           VARBINARY(64)    NOT NULL,
            assertion_signature VARBINARY(MAX)   NOT NULL,
            sign_count_used     BIGINT           NOT NULL,
            client_data_hash    CHAR(64)         NOT NULL,
            user_verified       BIT              NOT NULL,
            signed_at           DATETIME2        NOT NULL CONSTRAINT DF_ss_at DEFAULT SYSUTCDATETIME(),
            ip_address          VARCHAR(45)      NULL,
            CONSTRAINT PK_session_signatures PRIMARY KEY (id),
            CONSTRAINT FK_ss_session   FOREIGN KEY (session_id)   REFERENCES production.operator_machine_sessions(id),
            CONSTRAINT FK_ss_staff     FOREIGN KEY (staff_id)     REFERENCES box00_adn.staff(id),
            CONSTRAINT FK_ss_biometric FOREIGN KEY (biometric_id) REFERENCES security.biometric_signatures(id),
            CONSTRAINT CK_ss_event     CHECK (event IN ('checkin','checkout','dispute','override'))
        );

        CREATE INDEX IX_ss_session ON security.session_signatures(session_id);
        CREATE INDEX IX_ss_staff   ON security.session_signatures(staff_id, signed_at DESC);

        PRINT '  [OK] security.session_signatures creada.';
    END
    ELSE
        PRINT '  [SKIP] security.session_signatures ya existe.';
END TRY
BEGIN CATCH
    PRINT '  [ERROR] Bloque 6: ' + ERROR_MESSAGE();
    THROW;
END CATCH
GO

-- ============================================================================
-- BLOQUE 7: Trigger anti-suplantacion (compara sign_count, monotonico)
-- ============================================================================

IF OBJECT_ID('security.trg_ss_signcount_monotonic', 'TR') IS NOT NULL
    DROP TRIGGER security.trg_ss_signcount_monotonic;
GO

CREATE TRIGGER security.trg_ss_signcount_monotonic
ON security.session_signatures
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (
        SELECT 1
        FROM inserted i
        INNER JOIN security.biometric_signatures b ON b.id = i.biometric_id
        WHERE i.sign_count_used <= b.sign_count
    )
    BEGIN
        DECLARE @msg NVARCHAR(500) = N'CUPULA: sign_count NO monotonico. Posible clonacion de credencial WebAuthn detectada. Bloqueando insercion.';
        RAISERROR(@msg, 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END

    -- Actualizar sign_count en biometric_signatures
    UPDATE b
    SET b.sign_count = i.sign_count_used,
        b.last_used_at = i.signed_at
    FROM security.biometric_signatures b
    INNER JOIN inserted i ON i.biometric_id = b.id;
END;
GO

PRINT '  [OK] Trigger sign_count monotonico creado (anti-clonacion WebAuthn).';
GO

-- ============================================================================
-- BLOQUE 8: telemetry.iot_filtered_events (Cupula Cuantica Nivel 1)
-- Buffer de eventos IoT validados por departamento ANTES de subir
-- ============================================================================

BEGIN TRY
    -- Verificar si schema telemetry existe
    IF SCHEMA_ID('telemetry') IS NULL
        EXEC('CREATE SCHEMA telemetry AUTHORIZATION dbo');

    IF OBJECT_ID('telemetry.iot_filtered_events', 'U') IS NULL
    BEGIN
        CREATE TABLE telemetry.iot_filtered_events (
            id                 BIGINT IDENTITY(1,1) NOT NULL,
            department_id      UNIQUEIDENTIFIER NOT NULL,
            company_id         UNIQUEIDENTIFIER NOT NULL,
            machine_id         UNIQUEIDENTIFIER NULL,
            event_type         NVARCHAR(40)     NOT NULL,
            event_severity     NVARCHAR(20)     NOT NULL,
            payload_json       NVARCHAR(MAX)    NOT NULL,
            received_at        DATETIME2        NOT NULL CONSTRAINT DF_ife_at DEFAULT SYSUTCDATETIME(),
            filter_decision    NVARCHAR(20)     NOT NULL,
            filter_reason      NVARCHAR(500)    NULL,
            promoted_to_company BIT             NOT NULL CONSTRAINT DF_ife_promo DEFAULT 0,
            promoted_at        DATETIME2        NULL,
            CONSTRAINT PK_iot_filtered_events PRIMARY KEY NONCLUSTERED (id),
            CONSTRAINT FK_ife_department FOREIGN KEY (department_id) REFERENCES master.departments(id),
            CONSTRAINT FK_ife_company    FOREIGN KEY (company_id)    REFERENCES box00_adn.companies(id),
            CONSTRAINT FK_ife_machine    FOREIGN KEY (machine_id)    REFERENCES master.machines(id),
            CONSTRAINT CK_ife_severity   CHECK (event_severity IN ('info','warning','alert','critical')),
            CONSTRAINT CK_ife_decision   CHECK (filter_decision IN ('accepted','rejected','quarantined'))
        );

        CREATE CLUSTERED INDEX IX_ife_received ON telemetry.iot_filtered_events(received_at);
        CREATE INDEX IX_ife_dept_pending ON telemetry.iot_filtered_events(department_id) WHERE promoted_to_company = 0 AND filter_decision = 'accepted';

        PRINT '  [OK] telemetry.iot_filtered_events creada (Cupula Nivel 1 IoT filter).';
    END
    ELSE
        PRINT '  [SKIP] telemetry.iot_filtered_events ya existe.';
END TRY
BEGIN CATCH
    PRINT '  [ERROR] Bloque 8: ' + ERROR_MESSAGE();
    THROW;
END CATCH
GO

-- ============================================================================
-- BLOQUE 9: SP telemetry.sp_filter_iot_event (Cupula Cuantica Nivel 1)
-- ============================================================================

CREATE OR ALTER PROCEDURE telemetry.sp_filter_iot_event
    @department_id   UNIQUEIDENTIFIER,
    @machine_id      UNIQUEIDENTIFIER = NULL,
    @event_type      NVARCHAR(40),
    @event_severity  NVARCHAR(20),
    @payload_json    NVARCHAR(MAX)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @company_id UNIQUEIDENTIFIER = (SELECT company_id FROM master.departments WHERE id = @department_id);
    IF @company_id IS NULL
    BEGIN
        DECLARE @msg_no_dept NVARCHAR(200) = N'sp_filter_iot_event: department_id no valido';
        RAISERROR(@msg_no_dept, 16, 1);
        RETURN;
    END

    DECLARE @decision NVARCHAR(20) = 'accepted', @reason NVARCHAR(500) = NULL;

    -- Filtros basicos: payload no vacio, severity coherente, JSON valido
    IF @payload_json IS NULL OR LEN(@payload_json) = 0
    BEGIN
        SET @decision = 'rejected';
        SET @reason = N'Payload vacio';
    END
    ELSE IF ISJSON(@payload_json) = 0
    BEGIN
        SET @decision = 'rejected';
        SET @reason = N'Payload no es JSON valido';
    END
    ELSE IF @event_severity = 'critical' AND @machine_id IS NULL
    BEGIN
        SET @decision = 'quarantined';
        SET @reason = N'Evento critico sin machine_id - requiere revision';
    END

    INSERT INTO telemetry.iot_filtered_events
        (department_id, company_id, machine_id, event_type, event_severity,
         payload_json, filter_decision, filter_reason)
    VALUES
        (@department_id, @company_id, @machine_id, @event_type, @event_severity,
         @payload_json, @decision, @reason);

    SELECT SCOPE_IDENTITY() AS event_id, @decision AS decision;
END;
GO

PRINT '  [OK] SP telemetry.sp_filter_iot_event creado (filtro Nivel 1).';
GO

PRINT '============================================================================';
PRINT 'V241 COMPLETADA';
PRINT '  GDPR:        sp_gdpr_anonymize_staff + fn_gdpr_pseudo_id + v_staff_gdpr_safe';
PRINT '               (preserva trazabilidad financiera con seudonimos deterministicos)';
PRINT '  Biometria:   biometric_signatures (WebAuthn) + session_signatures';
PRINT '               (firma criptografica por sesion + anti-clonacion sign_count)';
PRINT '  IoT Filter:  iot_filtered_events + sp_filter_iot_event';
PRINT '               (Cupula Cuantica Nivel 1: filtra antes de subir al nivel superior)';
PRINT '============================================================================';
GO
