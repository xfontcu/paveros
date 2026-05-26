-- ═══════════════════════════════════════════════════════════════════════════════
-- CÚPULA CUÁNTICA - ESQUEMA MAESTRO (dome_master)
-- PaverBD - Sistema de Seguridad Centralizado
-- Versión: 1.1 | Fecha: 2026-02-09
-- Cumplimiento: TISAX (VDA-ISA), IATF 16949, RGPD, ISO 27001
-- ═══════════════════════════════════════════════════════════════════════════════
-- INSTRUCCIONES:
-- 1. Ejecutar en SSMS como usuario con permisos sysadmin
-- 2. La base de datos PaverBD debe existir previamente
-- 3. Este script es la FUENTE DE VERDAD para todas las cúpulas hijas
-- ═══════════════════════════════════════════════════════════════════════════════

USE PaverBD;
GO

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

-- ═══════════════════════════════════════════════════════════════════════════════
-- SECCIÓN 1: CREACIÓN DEL ESQUEMA MAESTRO
-- ═══════════════════════════════════════════════════════════════════════════════

IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = N'dome_master')
BEGIN
    EXEC('CREATE SCHEMA dome_master AUTHORIZATION dbo');
    PRINT '✅ Esquema dome_master creado correctamente';
END
ELSE
BEGIN
    PRINT '⚠️ Esquema dome_master ya existe';
END
GO

-- ═══════════════════════════════════════════════════════════════════════════════
-- SECCIÓN 2: TABLA ROLES_CATALOG (Debe crearse PRIMERO por las FK)
-- ═══════════════════════════════════════════════════════════════════════════════

IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name = 'roles_catalog' AND schema_id = SCHEMA_ID('dome_master'))
BEGIN
    CREATE TABLE dome_master.roles_catalog (
        role_id             TINYINT NOT NULL,
        role_name           NVARCHAR(100) NOT NULL,
        role_section        NVARCHAR(50) NOT NULL,
        scope               NVARCHAR(20) NOT NULL,
        mission             NVARCHAR(500) NOT NULL,
        obsession_pgo       NVARCHAR(500) NOT NULL,
        is_active           BIT DEFAULT 1,
        created_at          DATETIME2(3) DEFAULT SYSDATETIME(),
        CONSTRAINT PK_roles_catalog PRIMARY KEY (role_id)
    );
    PRINT '✅ Tabla roles_catalog creada';
END
GO

-- Insertar los 24 roles unificados (solo si está vacía)
IF NOT EXISTS (SELECT 1 FROM dome_master.roles_catalog)
BEGIN
    INSERT INTO dome_master.roles_catalog (role_id, role_name, role_section, scope, mission, obsession_pgo) VALUES
    (1,  'Arquitecto de Datos y DBA', 'FUSIONADO', 'OFICINA', 
        'Diseñar, implementar y mantener la estructura vertebral de datos.',
        'Normalización y Documentación.'),
    (2,  'Guardián de Ciberseguridad', 'FUSIONADO', 'TRANSVERSAL',
        'Blindar el activo digital contra amenazas y asegurar cumplimiento.',
        'Gestión de Identidades y Accesos.'),
    (3,  'Ingeniero DevOps e Infraestructura', 'FUSIONADO', 'OFICINA',
        'Garantizar disponibilidad continua sin detener operaciones.',
        'Automatización de Backups.'),
    (4,  'Especialista en Mantenimiento', 'FUSIONADO', 'FABRICA',
        'Transformar datos en alertas tempranas.',
        'Integridad de las Señales.'),
    (5,  'Líder de Calidad', 'FUSIONADO', 'TRANSVERSAL',
        'Garantizar estándares internacionales.',
        'Evidencia de la Verdad.'),
    (6,  'Gestor de Logística', 'FUSIONADO', 'FABRICA',
        'Integrar flujo físico con digital.',
        'Respeto al Tiempo y Espacio.'),
    (7,  'Analista Financiero', 'FUSIONADO', 'OFICINA',
        'Alinear datos con objetivos estratégicos.',
        'Relevancia del Dato.'),
    (8,  'Operario de Producción', 'HERENCIA', 'FABRICA',
        'Operar maquinaria y monitorizar rendimiento.',
        'Trazabilidad.'),
    (9,  'Inspector de Calidad', 'HERENCIA', 'FABRICA',
        'Controles de calidad en tiempo real.',
        'Zero Defects.'),
    (10, 'Técnico de Mantenimiento', 'HERENCIA', 'FABRICA',
        'Diagnosticar y reparar averías.',
        'Velocidad y Precisión.'),
    (11, 'Supervisor de Turno', 'HERENCIA', 'FABRICA',
        'Supervisar operaciones del turno.',
        'Reducción de Carga Cognitiva.'),
    (12, 'Representante de Ventas', 'HERENCIA', 'OFICINA',
        'Gestionar relación con clientes.',
        'Promesas Cumplidas.'),
    (13, 'Científico de Datos e IA', 'FILOSOFICO', 'OFICINA',
        'Transformar datos en conocimiento.',
        'Calidad del Dato de Entrada.'),
    (14, 'Desarrollador Backend', 'FILOSOFICO', 'OFICINA',
        'Construir motores de procesamiento.',
        'Rendimiento y Robustez.'),
    (15, 'Desarrollador Frontend', 'FILOSOFICO', 'OFICINA',
        'Traducir complejidad en herramientas visuales.',
        'Consistencia y Claridad.'),
    (16, 'Especialista Documentación', 'FILOSOFICO', 'TRANSVERSAL',
        'Estandarizar lógica comprensible.',
        'Semántica y Claridad Absoluta.'),
    (17, 'Consultor Gestión del Cambio', 'FILOSOFICO', 'TRANSVERSAL',
        'Asegurar adopción del sistema.',
        'Tasa de Adopción Real.'),
    (18, 'Experto Sostenibilidad', 'FILOSOFICO', 'OFICINA',
        'Integrar seguimiento ambiental.',
        'Generosidad Intergeneracional.'),
    (19, 'Especialista Hardware', 'FILOSOFICO', 'OFICINA',
        'Mantener servidores y redes.',
        'Continuidad Física del Dato.'),
    (20, 'Abogado Propiedad Industrial', 'FILOSOFICO', 'OFICINA',
        'Proteger propiedad intelectual.',
        'Protección del Legado.'),
    (21, 'Gestor Compras', 'OPERATIVO', 'OFICINA',
        'Gestionar proveedores.',
        'Anticipación.'),
    (22, 'Ingeniero de Proyectos', 'OPERATIVO', 'OFICINA',
        'Diseño técnico de productos.',
        'Diseño para el Compañero.'),
    (23, 'Planificador Producción', 'OPERATIVO', 'OFICINA',
        'Optimizar cronogramas.',
        'Equilibrio de Carga.'),
    (24, 'Especialista RRHH', 'OPERATIVO', 'OFICINA',
        'Gestión del personal.',
        'Desarrollo del Compañero.');
    PRINT '✅ 24 roles insertados';
END
GO

-- ═══════════════════════════════════════════════════════════════════════════════
-- SECCIÓN 3: TABLA IDENTITY_ANCHORS (con SYSTEM_VERSIONING correcto)
-- ═══════════════════════════════════════════════════════════════════════════════

IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name = 'identity_anchors' AND schema_id = SCHEMA_ID('dome_master'))
BEGIN
    CREATE TABLE dome_master.identity_anchors (
        anchor_uuid         UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID(),
        anchor_type         NVARCHAR(20) NOT NULL,
        display_name        NVARCHAR(100) NOT NULL,
        confidentiality_lvl TINYINT NOT NULL DEFAULT 2,
        company_id          NVARCHAR(10) NULL,
        department_id       NVARCHAR(10) NULL,
        role_id             TINYINT NULL,
        auth_hash           VARBINARY(512) NULL,
        biometric_hash      VARBINARY(512) NULL,
        last_auth_at        DATETIME2(3) NULL,
        failed_attempts     TINYINT DEFAULT 0,
        is_locked           BIT DEFAULT 0,
        is_active           BIT DEFAULT 1,
        created_at          DATETIME2(3) DEFAULT SYSDATETIME(),
        created_by          UNIQUEIDENTIFIER NULL,
        -- Columnas para SYSTEM_VERSIONING
        SysStartTime        DATETIME2 GENERATED ALWAYS AS ROW START NOT NULL,
        SysEndTime          DATETIME2 GENERATED ALWAYS AS ROW END NOT NULL,
        PERIOD FOR SYSTEM_TIME (SysStartTime, SysEndTime),
        -- Claves
        CONSTRAINT PK_identity_anchors PRIMARY KEY (anchor_uuid),
        CONSTRAINT CHK_anchor_type CHECK (anchor_type IN ('USER', 'SERVICE', 'BOX', 'MOTOR')),
        CONSTRAINT CHK_company CHECK (company_id IS NULL OR company_id IN ('PAVER', 'RELEM', 'FONTIME')),
        CONSTRAINT CHK_department CHECK (department_id IS NULL OR department_id IN ('ING', 'PROD', 'CAL', 'COMP', 'ADM', 'COM', 'RRHH')),
        CONSTRAINT FK_identity_role FOREIGN KEY (role_id) REFERENCES dome_master.roles_catalog(role_id)
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = dome_master.identity_anchors_history));
    PRINT '✅ Tabla identity_anchors creada con SYSTEM_VERSIONING';
END
GO

-- ═══════════════════════════════════════════════════════════════════════════════
-- SECCIÓN 4: TABLA SECURITY_POLICIES (con SYSTEM_VERSIONING correcto)
-- ═══════════════════════════════════════════════════════════════════════════════

IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name = 'security_policies' AND schema_id = SCHEMA_ID('dome_master'))
BEGIN
    CREATE TABLE dome_master.security_policies (
        policy_uuid         UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID(),
        policy_name         NVARCHAR(100) NOT NULL,
        target_schema       NVARCHAR(50) NOT NULL,
        target_object       NVARCHAR(128) NULL,
        role_id             TINYINT NOT NULL,
        can_create          BIT DEFAULT 0,
        can_read            BIT DEFAULT 1,
        can_update          BIT DEFAULT 0,
        can_delete          BIT DEFAULT 0,
        can_execute         BIT DEFAULT 0,
        inherits_from_parent BIT DEFAULT 1,
        override_parent     BIT DEFAULT 0,
        valid_from          DATETIME2(3) DEFAULT SYSDATETIME(),
        valid_until         DATETIME2(3) NULL,
        created_at          DATETIME2(3) DEFAULT SYSDATETIME(),
        created_by          UNIQUEIDENTIFIER NULL,
        -- Columnas para SYSTEM_VERSIONING
        SysStartTime        DATETIME2 GENERATED ALWAYS AS ROW START NOT NULL,
        SysEndTime          DATETIME2 GENERATED ALWAYS AS ROW END NOT NULL,
        PERIOD FOR SYSTEM_TIME (SysStartTime, SysEndTime),
        -- Claves
        CONSTRAINT PK_security_policies PRIMARY KEY (policy_uuid),
        CONSTRAINT FK_policies_role FOREIGN KEY (role_id) REFERENCES dome_master.roles_catalog(role_id)
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = dome_master.security_policies_history));
    PRINT '✅ Tabla security_policies creada con SYSTEM_VERSIONING';
END
GO

-- ═══════════════════════════════════════════════════════════════════════════════
-- SECCIÓN 5: TABLA AUDIT_LEDGER (Registro Inmutable sin LEDGER feature)
-- Usamos diseño append-only con trigger de protección
-- ═══════════════════════════════════════════════════════════════════════════════

IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name = 'audit_ledger' AND schema_id = SCHEMA_ID('dome_master'))
BEGIN
    CREATE TABLE dome_master.audit_ledger (
        ledger_id           BIGINT IDENTITY(1,1) NOT NULL,
        event_uuid          UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID(),
        actor_uuid          UNIQUEIDENTIFIER NOT NULL,
        actor_ip            NVARCHAR(45) NULL,
        actor_hostname      NVARCHAR(100) NULL,
        action_type         NVARCHAR(20) NOT NULL,
        target_schema       NVARCHAR(50) NULL,
        target_object       NVARCHAR(128) NULL,
        target_record_id    NVARCHAR(100) NULL,
        action_details      NVARCHAR(MAX) NULL,
        old_values_json     NVARCHAR(MAX) NULL,
        new_values_json     NVARCHAR(MAX) NULL,
        was_successful      BIT NOT NULL DEFAULT 1,
        error_message       NVARCHAR(500) NULL,
        confidentiality_lvl TINYINT DEFAULT 2,
        recorded_at         DATETIME2(7) NOT NULL DEFAULT SYSUTCDATETIME(),
        -- Hash de integridad (simula inmutabilidad)
        row_hash AS HASHBYTES('SHA2_256', 
            CONCAT(CAST(ledger_id AS NVARCHAR), '|', CAST(event_uuid AS NVARCHAR(36)), '|', 
                   CAST(actor_uuid AS NVARCHAR(36)), '|', action_type, '|', 
                   CONVERT(NVARCHAR(30), recorded_at, 126))) PERSISTED,
        CONSTRAINT PK_audit_ledger PRIMARY KEY (ledger_id)
    );
    PRINT '✅ Tabla audit_ledger creada con hash de integridad';
END
GO

-- Trigger para proteger audit_ledger de UPDATE y DELETE
IF EXISTS (SELECT 1 FROM sys.triggers WHERE name = 'TR_audit_ledger_immutable')
    DROP TRIGGER dome_master.TR_audit_ledger_immutable;
GO

CREATE TRIGGER dome_master.TR_audit_ledger_immutable
ON dome_master.audit_ledger
INSTEAD OF UPDATE, DELETE
AS
BEGIN
    RAISERROR('CÚPULA CUÁNTICA: La tabla audit_ledger es INMUTABLE. UPDATE y DELETE están prohibidos.', 16, 1);
    ROLLBACK TRANSACTION;
END;
GO

PRINT '✅ Trigger de inmutabilidad creado en audit_ledger';
GO

-- ═══════════════════════════════════════════════════════════════════════════════
-- SECCIÓN 6: TABLA THREAT_LOG (Registro de Amenazas)
-- ═══════════════════════════════════════════════════════════════════════════════

IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name = 'threat_log' AND schema_id = SCHEMA_ID('dome_master'))
BEGIN
    CREATE TABLE dome_master.threat_log (
        threat_id           BIGINT IDENTITY(1,1) NOT NULL,
        threat_uuid         UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID(),
        source_ip           NVARCHAR(45) NOT NULL,
        source_hostname     NVARCHAR(100) NULL,
        source_user         NVARCHAR(100) NULL,
        threat_type         NVARCHAR(50) NOT NULL,
        severity_level      TINYINT NOT NULL DEFAULT 3,
        target_schema       NVARCHAR(50) NULL,
        target_object       NVARCHAR(128) NULL,
        attack_vector       NVARCHAR(MAX) NULL,
        was_blocked         BIT DEFAULT 1,
        response_action     NVARCHAR(100) NULL,
        detected_at         DATETIME2(7) NOT NULL DEFAULT SYSUTCDATETIME(),
        CONSTRAINT PK_threat_log PRIMARY KEY (threat_id)
    );
    PRINT '✅ Tabla threat_log creada';
END
GO

-- ═══════════════════════════════════════════════════════════════════════════════
-- SECCIÓN 7: ÍNDICES PARA RENDIMIENTO
-- ═══════════════════════════════════════════════════════════════════════════════

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_identity_company_dept')
    CREATE NONCLUSTERED INDEX IX_identity_company_dept 
    ON dome_master.identity_anchors (company_id, department_id) 
    INCLUDE (role_id, is_active);

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_audit_actor_time')
    CREATE NONCLUSTERED INDEX IX_audit_actor_time 
    ON dome_master.audit_ledger (actor_uuid, recorded_at DESC);

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_threat_severity')
    CREATE NONCLUSTERED INDEX IX_threat_severity 
    ON dome_master.threat_log (severity_level, detected_at DESC);

GO

PRINT '✅ Índices de rendimiento creados';
PRINT '';
PRINT '═══════════════════════════════════════════════════════════════════════════════';
PRINT '  CÚPULA MAESTRA (dome_master) CREADA EXITOSAMENTE';
PRINT '  Tablas: roles_catalog, identity_anchors, security_policies, audit_ledger, threat_log';
PRINT '  Siguiente: Ejecutar script de esquemas de empresa';
PRINT '═══════════════════════════════════════════════════════════════════════════════';
GO
