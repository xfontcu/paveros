-- ═══════════════════════════════════════════════════════════════════════════════
-- CÚPULA CUÁNTICA - BIOMETRÍA CONDUCTUAL
-- Sistema de Detección de Suplantación de Identidad
-- Versión: 1.0 | Fecha: 2026-02-09
-- ═══════════════════════════════════════════════════════════════════════════════

USE PaverBD;
GO

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

-- ═══════════════════════════════════════════════════════════════════════════════
-- SECCIÓN 1: EXTENSIÓN MULTI-ROL
-- ═══════════════════════════════════════════════════════════════════════════════

IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name = 'identity_roles' AND schema_id = SCHEMA_ID('dome_master'))
BEGIN
    CREATE TABLE dome_master.identity_roles (
        assignment_uuid     UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID(),
        anchor_uuid         UNIQUEIDENTIFIER NOT NULL,
        role_id             TINYINT NOT NULL,
        is_primary          BIT DEFAULT 0,
        assigned_at         DATETIME2(3) DEFAULT SYSDATETIME(),
        assigned_by         UNIQUEIDENTIFIER NULL,
        is_active           BIT DEFAULT 1,
        CONSTRAINT PK_identity_roles PRIMARY KEY (assignment_uuid),
        CONSTRAINT FK_identrole_anchor FOREIGN KEY (anchor_uuid) REFERENCES dome_master.identity_anchors(anchor_uuid),
        CONSTRAINT FK_identrole_role FOREIGN KEY (role_id) REFERENCES dome_master.roles_catalog(role_id)
    );
    PRINT '✅ Tabla identity_roles creada (multi-rol habilitado)';
END
GO

-- ═══════════════════════════════════════════════════════════════════════════════
-- SECCIÓN 2: ROL ESPECIAL - SOBERANO DEL SISTEMA
-- ═══════════════════════════════════════════════════════════════════════════════

IF NOT EXISTS (SELECT 1 FROM dome_master.roles_catalog WHERE role_id = 25)
BEGIN
    INSERT INTO dome_master.roles_catalog (role_id, role_name, role_section, scope, mission, obsession_pgo)
    VALUES (
        25, 
        'Soberano del Sistema', 
        'ARQUITECTO', 
        'OMNIPRESENTE',
        'Acceso total. Arquitecto fundador. Puede modificar estructura, crear roles y auditar todo.',
        'Coherencia Arquitectónica. El sistema debe evolucionar manteniendo la filosofía PGO.'
    );
    PRINT '✅ Rol 25: Soberano del Sistema creado';
END
GO

-- ═══════════════════════════════════════════════════════════════════════════════
-- SECCIÓN 3: IDENTIDAD DE FONTCU
-- ═══════════════════════════════════════════════════════════════════════════════

DECLARE @fontcu_uuid UNIQUEIDENTIFIER;

-- Verificar si ya existe
IF NOT EXISTS (SELECT 1 FROM dome_master.identity_anchors WHERE display_name = 'Fontcu')
BEGIN
    INSERT INTO dome_master.identity_anchors 
    (anchor_type, display_name, confidentiality_lvl, company_id, department_id, is_active)
    VALUES 
    ('USER', 'Fontcu', 4, NULL, NULL, 1);
    
    SELECT @fontcu_uuid = anchor_uuid FROM dome_master.identity_anchors WHERE display_name = 'Fontcu';
    
    -- Asignar Rol Soberano como primario
    INSERT INTO dome_master.identity_roles (anchor_uuid, role_id, is_primary)
    VALUES (@fontcu_uuid, 25, 1);
    
    -- Asignar roles adicionales
    INSERT INTO dome_master.identity_roles (anchor_uuid, role_id, is_primary)
    VALUES 
        (@fontcu_uuid, 1, 0),  -- Arquitecto de Datos
        (@fontcu_uuid, 2, 0),  -- Guardián Ciberseguridad
        (@fontcu_uuid, 13, 0); -- Científico de Datos e IA
    
    PRINT '✅ Usuario Fontcu creado con 4 roles (Soberano, Arquitecto, Guardián, Científico IA)';
END
ELSE
BEGIN
    PRINT '⚠️ Usuario Fontcu ya existe';
END
GO

-- ═══════════════════════════════════════════════════════════════════════════════
-- SECCIÓN 4: PERFILES BIOMÉTRICOS CONDUCTUALES
-- ═══════════════════════════════════════════════════════════════════════════════

IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name = 'behavioral_profiles' AND schema_id = SCHEMA_ID('dome_master'))
BEGIN
    CREATE TABLE dome_master.behavioral_profiles (
        profile_uuid        UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID(),
        anchor_uuid         UNIQUEIDENTIFIER NOT NULL,
        
        -- PATRONES DE RATÓN
        avg_mouse_speed     DECIMAL(10,2) NULL,
        avg_click_interval  INT NULL,
        mouse_trajectory    NVARCHAR(50) NULL,
        
        -- PATRONES DE TECLADO
        avg_typing_speed    DECIMAL(10,2) NULL,
        avg_key_hold_time   INT NULL,
        avg_key_interval    INT NULL,
        typing_rhythm       VARBINARY(MAX) NULL,
        
        -- PATRONES DE NAVEGACIÓN
        common_paths_json   NVARCHAR(MAX) NULL,
        avg_session_duration INT NULL,
        preferred_hours     NVARCHAR(100) NULL,
        
        -- METADATOS
        samples_collected   INT DEFAULT 0,
        last_updated        DATETIME2(3) DEFAULT SYSDATETIME(),
        confidence_score    DECIMAL(5,2) DEFAULT 0.0,
        
        CONSTRAINT PK_behavioral_profiles PRIMARY KEY (profile_uuid),
        CONSTRAINT FK_behavioral_anchor FOREIGN KEY (anchor_uuid) REFERENCES dome_master.identity_anchors(anchor_uuid)
    );
    PRINT '✅ Tabla behavioral_profiles creada';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_behavioral_anchor' AND object_id = OBJECT_ID('dome_master.behavioral_profiles'))
    CREATE INDEX IX_behavioral_anchor ON dome_master.behavioral_profiles(anchor_uuid);
GO

-- ═══════════════════════════════════════════════════════════════════════════════
-- SECCIÓN 5: TELEMETRÍA DE USUARIO (Eventos de uso)
-- ═══════════════════════════════════════════════════════════════════════════════

IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name = 'user_telemetry' AND schema_id = SCHEMA_ID('dome_master'))
BEGIN
    CREATE TABLE dome_master.user_telemetry (
        event_uuid          UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID(),
        anchor_uuid         UNIQUEIDENTIFIER NOT NULL,
        session_uuid        UNIQUEIDENTIFIER NOT NULL,
        
        -- EVENTO
        event_type          NVARCHAR(20) NOT NULL,
        event_timestamp     DATETIME2(7) DEFAULT SYSUTCDATETIME(),
        
        -- DATOS DEL EVENTO
        mouse_x             INT NULL,
        mouse_y             INT NULL,
        mouse_speed         DECIMAL(10,2) NULL,
        key_pressed         NVARCHAR(10) NULL,
        key_hold_duration   INT NULL,
        page_url            NVARCHAR(500) NULL,
        
        -- CONTEXTO
        device_fingerprint  NVARCHAR(100) NULL,
        ip_address          NVARCHAR(45) NULL,
        user_agent          NVARCHAR(500) NULL,
        
        CONSTRAINT PK_user_telemetry PRIMARY KEY (event_uuid)
    );
    PRINT '✅ Tabla user_telemetry creada';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_telemetry_session' AND object_id = OBJECT_ID('dome_master.user_telemetry'))
    CREATE INDEX IX_telemetry_session ON dome_master.user_telemetry (session_uuid, event_timestamp);

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_telemetry_user' AND object_id = OBJECT_ID('dome_master.user_telemetry'))
    CREATE INDEX IX_telemetry_user ON dome_master.user_telemetry (anchor_uuid, event_timestamp DESC);
GO

-- ═══════════════════════════════════════════════════════════════════════════════
-- SECCIÓN 6: SESIONES CON ANÁLISIS DE ANOMALÍAS
-- ═══════════════════════════════════════════════════════════════════════════════

IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name = 'user_sessions' AND schema_id = SCHEMA_ID('dome_master'))
BEGIN
    CREATE TABLE dome_master.user_sessions (
        session_uuid        UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID(),
        anchor_uuid         UNIQUEIDENTIFIER NOT NULL,
        
        -- SESIÓN
        session_start       DATETIME2(7) NOT NULL DEFAULT SYSUTCDATETIME(),
        session_end         DATETIME2(7) NULL,
        ip_address          NVARCHAR(45) NULL,
        device_fingerprint  NVARCHAR(100) NULL,
        
        -- ANÁLISIS DE ANOMALÍA
        anomaly_score       DECIMAL(5,2) DEFAULT 0.0,
        was_terminated      BIT DEFAULT 0,
        termination_reason  NVARCHAR(200) NULL,
        
        -- FLAGS DE ALERTA
        mouse_anomaly       BIT DEFAULT 0,
        keyboard_anomaly    BIT DEFAULT 0,
        navigation_anomaly  BIT DEFAULT 0,
        time_anomaly        BIT DEFAULT 0,
        geo_anomaly         BIT DEFAULT 0,
        
        CONSTRAINT PK_user_sessions PRIMARY KEY (session_uuid),
        CONSTRAINT FK_session_anchor FOREIGN KEY (anchor_uuid) REFERENCES dome_master.identity_anchors(anchor_uuid)
    );
    PRINT '✅ Tabla user_sessions creada';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_sessions_user' AND object_id = OBJECT_ID('dome_master.user_sessions'))
    CREATE INDEX IX_sessions_user ON dome_master.user_sessions (anchor_uuid, session_start DESC);

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_sessions_anomaly' AND object_id = OBJECT_ID('dome_master.user_sessions'))
    CREATE INDEX IX_sessions_anomaly ON dome_master.user_sessions (anomaly_score DESC) WHERE was_terminated = 1;
GO

-- ═══════════════════════════════════════════════════════════════════════════════
-- SECCIÓN 7: PROCEDIMIENTOS ALMACENADOS
-- ═══════════════════════════════════════════════════════════════════════════════

-- 7.1 Actualizar Perfil Conductual
IF EXISTS (SELECT 1 FROM sys.procedures WHERE name = 'sp_update_behavioral_profile' AND schema_id = SCHEMA_ID('dome_master'))
    DROP PROCEDURE dome_master.sp_update_behavioral_profile;
GO

CREATE PROCEDURE dome_master.sp_update_behavioral_profile
    @anchor_uuid UNIQUEIDENTIFIER,
    @session_uuid UNIQUEIDENTIFIER
AS
BEGIN
    SET NOCOUNT ON;
    
    DECLARE @avg_mouse_speed DECIMAL(10,2);
    DECLARE @avg_typing_speed DECIMAL(10,2);
    DECLARE @avg_click_interval INT;
    DECLARE @session_duration INT;
    
    -- Calcular métricas de ratón
    SELECT @avg_mouse_speed = AVG(mouse_speed)
    FROM dome_master.user_telemetry
    WHERE session_uuid = @session_uuid AND event_type = 'MOUSE_MOVE';
    
    -- Calcular intervalo entre clicks usando subconsulta con LAG
    WITH click_intervals AS (
        SELECT 
            DATEDIFF(MILLISECOND, 
                LAG(event_timestamp) OVER (ORDER BY event_timestamp), 
                event_timestamp) AS interval_ms
        FROM dome_master.user_telemetry
        WHERE session_uuid = @session_uuid AND event_type = 'CLICK'
    )
    SELECT @avg_click_interval = AVG(interval_ms)
    FROM click_intervals
    WHERE interval_ms IS NOT NULL;
    
    -- Calcular velocidad de tecleo (aproximación)
    SELECT 
        @avg_typing_speed = COUNT(*) * 60.0 / NULLIF(DATEDIFF(SECOND, MIN(event_timestamp), MAX(event_timestamp)), 0)
    FROM dome_master.user_telemetry
    WHERE session_uuid = @session_uuid AND event_type = 'KEYPRESS';
    
    -- Duración de sesión
    SELECT 
        @session_duration = DATEDIFF(MINUTE, session_start, ISNULL(session_end, SYSDATETIME()))
    FROM dome_master.user_sessions
    WHERE session_uuid = @session_uuid;
    
    -- Actualizar o insertar perfil
    MERGE dome_master.behavioral_profiles AS target
    USING (SELECT @anchor_uuid AS anchor_uuid) AS source
    ON target.anchor_uuid = source.anchor_uuid
    WHEN MATCHED THEN
        UPDATE SET 
            avg_mouse_speed = (target.avg_mouse_speed * target.samples_collected + ISNULL(@avg_mouse_speed, target.avg_mouse_speed)) / (target.samples_collected + 1),
            avg_typing_speed = (target.avg_typing_speed * target.samples_collected + ISNULL(@avg_typing_speed, target.avg_typing_speed)) / (target.samples_collected + 1),
            avg_click_interval = (target.avg_click_interval * target.samples_collected + ISNULL(@avg_click_interval, target.avg_click_interval)) / (target.samples_collected + 1),
            avg_session_duration = (target.avg_session_duration * target.samples_collected + ISNULL(@session_duration, target.avg_session_duration)) / (target.samples_collected + 1),
            samples_collected = target.samples_collected + 1,
            last_updated = SYSDATETIME(),
            confidence_score = CASE 
                WHEN target.samples_collected + 1 >= 10 THEN 100 
                ELSE (target.samples_collected + 1) * 10 
            END
    WHEN NOT MATCHED THEN
        INSERT (anchor_uuid, avg_mouse_speed, avg_typing_speed, avg_click_interval, avg_session_duration, samples_collected, confidence_score)
        VALUES (@anchor_uuid, @avg_mouse_speed, @avg_typing_speed, @avg_click_interval, @session_duration, 1, 10);
END;
GO

PRINT '✅ Procedimiento sp_update_behavioral_profile creado';
GO

-- 7.2 Detectar Anomalías en Sesión
IF EXISTS (SELECT 1 FROM sys.procedures WHERE name = 'sp_detect_session_anomaly' AND schema_id = SCHEMA_ID('dome_master'))
    DROP PROCEDURE dome_master.sp_detect_session_anomaly;
GO

CREATE PROCEDURE dome_master.sp_detect_session_anomaly
    @session_uuid UNIQUEIDENTIFIER,
    @anchor_uuid UNIQUEIDENTIFIER,
    @anomaly_score DECIMAL(5,2) OUTPUT,
    @should_terminate BIT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    
    DECLARE @current_mouse_speed DECIMAL(10,2);
    DECLARE @current_typing_speed DECIMAL(10,2);
    DECLARE @profile_mouse_speed DECIMAL(10,2);
    DECLARE @profile_typing_speed DECIMAL(10,2);
    DECLARE @mouse_deviation DECIMAL(5,2);
    DECLARE @keyboard_deviation DECIMAL(5,2);
    DECLARE @confidence DECIMAL(5,2);
    
    -- Obtener métricas actuales de la sesión
    SELECT @current_mouse_speed = AVG(mouse_speed)
    FROM dome_master.user_telemetry
    WHERE session_uuid = @session_uuid AND event_type = 'MOUSE_MOVE';
    
    SELECT @current_typing_speed = COUNT(*) * 60.0 / NULLIF(DATEDIFF(SECOND, MIN(event_timestamp), MAX(event_timestamp)), 0)
    FROM dome_master.user_telemetry
    WHERE session_uuid = @session_uuid AND event_type = 'KEYPRESS';
    
    -- Obtener perfil histórico
    SELECT 
        @profile_mouse_speed = avg_mouse_speed,
        @profile_typing_speed = avg_typing_speed,
        @confidence = confidence_score
    FROM dome_master.behavioral_profiles
    WHERE anchor_uuid = @anchor_uuid;
    
    -- Si no hay perfil, no hay anomalía (usuario nuevo)
    IF @profile_mouse_speed IS NULL
    BEGIN
        SET @anomaly_score = 0;
        SET @should_terminate = 0;
        RETURN;
    END;
    
    -- Calcular desviaciones (porcentaje)
    SET @mouse_deviation = ABS(ISNULL(@current_mouse_speed, @profile_mouse_speed) - @profile_mouse_speed) / NULLIF(@profile_mouse_speed, 1) * 100;
    SET @keyboard_deviation = ABS(ISNULL(@current_typing_speed, @profile_typing_speed) - @profile_typing_speed) / NULLIF(@profile_typing_speed, 1) * 100;
    
    -- Puntuación de anomalía ponderada
    SET @anomaly_score = (@mouse_deviation * 0.5 + @keyboard_deviation * 0.5) * (@confidence / 100.0);
    
    -- Límite de anomalía: 70 = alta sospecha
    SET @should_terminate = CASE WHEN @anomaly_score >= 70 THEN 1 ELSE 0 END;
    
    -- Actualizar tabla de sesiones
    UPDATE dome_master.user_sessions
    SET 
        anomaly_score = @anomaly_score,
        mouse_anomaly = CASE WHEN @mouse_deviation > 40 THEN 1 ELSE 0 END,
        keyboard_anomaly = CASE WHEN @keyboard_deviation > 40 THEN 1 ELSE 0 END,
        was_terminated = @should_terminate,
        termination_reason = CASE WHEN @should_terminate = 1 THEN 'BEHAVIORAL_ANOMALY_DETECTED' ELSE NULL END
    WHERE session_uuid = @session_uuid;
    
    -- Registrar en threat_log si hay anomalía crítica
    IF @should_terminate = 1
    BEGIN
        INSERT INTO dome_master.threat_log 
        (source_ip, source_user, threat_type, severity_level, target_schema, attack_vector, was_blocked, response_action)
        SELECT 
            s.ip_address,
            i.display_name,
            'IDENTITY_SPOOFING',
            4, -- Critical
            'dome_master',
            CONCAT('Anomaly Score: ', CAST(@anomaly_score AS NVARCHAR(10)), '%'),
            1,
            'SESSION_TERMINATED'
        FROM dome_master.user_sessions s
        INNER JOIN dome_master.identity_anchors i ON s.anchor_uuid = i.anchor_uuid
        WHERE s.session_uuid = @session_uuid;
    END;
END;
GO

PRINT '✅ Procedimiento sp_detect_session_anomaly creado';
GO

-- ═══════════════════════════════════════════════════════════════════════════════
-- SECCIÓN 8: VISTA CONSOLIDADA PARA DASHBOARD
-- ═══════════════════════════════════════════════════════════════════════════════

IF EXISTS (SELECT 1 FROM sys.views WHERE name = 'v_user_security_dashboard' AND schema_id = SCHEMA_ID('dome_master'))
    DROP VIEW dome_master.v_user_security_dashboard;
GO

CREATE VIEW dome_master.v_user_security_dashboard AS
SELECT 
    i.anchor_uuid,
    i.display_name,
    i.anchor_type,
    i.is_active,
    i.is_locked,
    p.confidence_score AS behavioral_confidence,
    p.samples_collected AS training_sessions,
    s.total_sessions,
    s.anomalous_sessions,
    s.terminated_sessions,
    s.last_login
FROM dome_master.identity_anchors i
LEFT JOIN dome_master.behavioral_profiles p ON i.anchor_uuid = p.anchor_uuid
LEFT JOIN (
    SELECT 
        anchor_uuid,
        COUNT(*) AS total_sessions,
        SUM(CASE WHEN anomaly_score > 50 THEN 1 ELSE 0 END) AS anomalous_sessions,
        SUM(CASE WHEN was_terminated = 1 THEN 1 ELSE 0 END) AS terminated_sessions,
        MAX(session_start) AS last_login
    FROM dome_master.user_sessions
    GROUP BY anchor_uuid
) s ON i.anchor_uuid = s.anchor_uuid;
GO

PRINT '✅ Vista v_user_security_dashboard creada';
GO

PRINT '';
PRINT '═══════════════════════════════════════════════════════════════════════════════';
PRINT '  SISTEMA DE BIOMETRÍA CONDUCTUAL IMPLEMENTADO';
PRINT '  - Multi-rol habilitado (tabla identity_roles)';
PRINT '  - Rol 25: Soberano del Sistema creado';
PRINT '  - Usuario Fontcu creado con 4 roles';
PRINT '  - 4 tablas nuevas: behavioral_profiles, user_telemetry, user_sessions, identity_roles';
PRINT '  - 2 procedimientos: sp_update_behavioral_profile, sp_detect_session_anomaly';
PRINT '  - 1 vista: v_user_security_dashboard';
PRINT '═══════════════════════════════════════════════════════════════════════════════';
GO
