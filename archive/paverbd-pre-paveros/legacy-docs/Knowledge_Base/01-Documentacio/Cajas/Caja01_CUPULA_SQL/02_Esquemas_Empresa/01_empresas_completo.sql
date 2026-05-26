-- ═══════════════════════════════════════════════════════════════════════════════
-- CÚPULA CUÁNTICA - ESQUEMAS DE EMPRESA
-- PaverBD - Cúpulas de Pàver, Relem y Fontime
-- ═══════════════════════════════════════════════════════════════════════════════

USE PaverBD;
GO

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

-- ═══════════════════════════════════════════════════════════════════════════════
-- SECCIÓN 1: CREACIÓN DE ESQUEMAS DE EMPRESA
-- ═══════════════════════════════════════════════════════════════════════════════

IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = N'dome_paver')
    EXEC('CREATE SCHEMA dome_paver AUTHORIZATION dbo');
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = N'dome_relem')
    EXEC('CREATE SCHEMA dome_relem AUTHORIZATION dbo');
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = N'dome_fontime')
    EXEC('CREATE SCHEMA dome_fontime AUTHORIZATION dbo');
GO

PRINT '✅ Esquemas de empresa creados: dome_paver, dome_relem, dome_fontime';
GO

-- ═══════════════════════════════════════════════════════════════════════════════
-- SECCIÓN 2: TABLAS IDENTITY_ANCHORS POR EMPRESA
-- ═══════════════════════════════════════════════════════════════════════════════

-- PÀVER
IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name = 'identity_anchors' AND schema_id = SCHEMA_ID('dome_paver'))
BEGIN
    CREATE TABLE dome_paver.identity_anchors (
        anchor_uuid         UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID(),
        anchor_type         NVARCHAR(20) NOT NULL,
        display_name        NVARCHAR(100) NOT NULL,
        confidentiality_lvl TINYINT NOT NULL DEFAULT 2,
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
        SysStartTime        DATETIME2 GENERATED ALWAYS AS ROW START NOT NULL,
        SysEndTime          DATETIME2 GENERATED ALWAYS AS ROW END NOT NULL,
        PERIOD FOR SYSTEM_TIME (SysStartTime, SysEndTime),
        CONSTRAINT PK_paver_identity PRIMARY KEY (anchor_uuid),
        CONSTRAINT CHK_paver_dept CHECK (department_id IN ('ING', 'PROD', 'CAL', 'COMP', 'ADM', 'COM', 'RRHH')),
        CONSTRAINT FK_paver_role FOREIGN KEY (role_id) REFERENCES dome_master.roles_catalog(role_id)
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = dome_paver.identity_anchors_history));
    PRINT '✅ Tabla dome_paver.identity_anchors creada';
END
GO

-- RELEM
IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name = 'identity_anchors' AND schema_id = SCHEMA_ID('dome_relem'))
BEGIN
    CREATE TABLE dome_relem.identity_anchors (
        anchor_uuid         UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID(),
        anchor_type         NVARCHAR(20) NOT NULL,
        display_name        NVARCHAR(100) NOT NULL,
        confidentiality_lvl TINYINT NOT NULL DEFAULT 2,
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
        SysStartTime        DATETIME2 GENERATED ALWAYS AS ROW START NOT NULL,
        SysEndTime          DATETIME2 GENERATED ALWAYS AS ROW END NOT NULL,
        PERIOD FOR SYSTEM_TIME (SysStartTime, SysEndTime),
        CONSTRAINT PK_relem_identity PRIMARY KEY (anchor_uuid),
        CONSTRAINT CHK_relem_dept CHECK (department_id IN ('ING', 'PROD', 'CAL', 'COMP', 'ADM', 'COM', 'RRHH')),
        CONSTRAINT FK_relem_role FOREIGN KEY (role_id) REFERENCES dome_master.roles_catalog(role_id)
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = dome_relem.identity_anchors_history));
    PRINT '✅ Tabla dome_relem.identity_anchors creada';
END
GO

-- FONTIME
IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name = 'identity_anchors' AND schema_id = SCHEMA_ID('dome_fontime'))
BEGIN
    CREATE TABLE dome_fontime.identity_anchors (
        anchor_uuid         UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID(),
        anchor_type         NVARCHAR(20) NOT NULL,
        display_name        NVARCHAR(100) NOT NULL,
        confidentiality_lvl TINYINT NOT NULL DEFAULT 2,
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
        SysStartTime        DATETIME2 GENERATED ALWAYS AS ROW START NOT NULL,
        SysEndTime          DATETIME2 GENERATED ALWAYS AS ROW END NOT NULL,
        PERIOD FOR SYSTEM_TIME (SysStartTime, SysEndTime),
        CONSTRAINT PK_fontime_identity PRIMARY KEY (anchor_uuid),
        CONSTRAINT CHK_fontime_dept CHECK (department_id IN ('ING', 'PROD', 'CAL', 'COMP', 'ADM', 'COM', 'RRHH')),
        CONSTRAINT FK_fontime_role FOREIGN KEY (role_id) REFERENCES dome_master.roles_catalog(role_id)
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = dome_fontime.identity_anchors_history));
    PRINT '✅ Tabla dome_fontime.identity_anchors creada';
END
GO

-- ═══════════════════════════════════════════════════════════════════════════════
-- SECCIÓN 3: AUDIT_LEDGER POR EMPRESA (Aislamiento físico TISAX)
-- ═══════════════════════════════════════════════════════════════════════════════

-- PÀVER
IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name = 'audit_ledger' AND schema_id = SCHEMA_ID('dome_paver'))
BEGIN
    CREATE TABLE dome_paver.audit_ledger (
        ledger_id           BIGINT IDENTITY(1,1) NOT NULL,
        event_uuid          UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID(),
        actor_uuid          UNIQUEIDENTIFIER NOT NULL,
        actor_ip            NVARCHAR(45) NULL,
        action_type         NVARCHAR(20) NOT NULL,
        target_object       NVARCHAR(128) NULL,
        target_record_id    NVARCHAR(100) NULL,
        action_details      NVARCHAR(MAX) NULL,
        was_successful      BIT NOT NULL DEFAULT 1,
        confidentiality_lvl TINYINT DEFAULT 2,
        recorded_at         DATETIME2(7) NOT NULL DEFAULT SYSUTCDATETIME(),
        row_hash AS HASHBYTES('SHA2_256', CONCAT(CAST(ledger_id AS NVARCHAR), '|', action_type, '|', CONVERT(NVARCHAR(30), recorded_at, 126))) PERSISTED,
        CONSTRAINT PK_paver_ledger PRIMARY KEY (ledger_id)
    );
    PRINT '✅ Tabla dome_paver.audit_ledger creada';
END
GO

-- RELEM
IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name = 'audit_ledger' AND schema_id = SCHEMA_ID('dome_relem'))
BEGIN
    CREATE TABLE dome_relem.audit_ledger (
        ledger_id           BIGINT IDENTITY(1,1) NOT NULL,
        event_uuid          UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID(),
        actor_uuid          UNIQUEIDENTIFIER NOT NULL,
        actor_ip            NVARCHAR(45) NULL,
        action_type         NVARCHAR(20) NOT NULL,
        target_object       NVARCHAR(128) NULL,
        target_record_id    NVARCHAR(100) NULL,
        action_details      NVARCHAR(MAX) NULL,
        was_successful      BIT NOT NULL DEFAULT 1,
        confidentiality_lvl TINYINT DEFAULT 2,
        recorded_at         DATETIME2(7) NOT NULL DEFAULT SYSUTCDATETIME(),
        row_hash AS HASHBYTES('SHA2_256', CONCAT(CAST(ledger_id AS NVARCHAR), '|', action_type, '|', CONVERT(NVARCHAR(30), recorded_at, 126))) PERSISTED,
        CONSTRAINT PK_relem_ledger PRIMARY KEY (ledger_id)
    );
    PRINT '✅ Tabla dome_relem.audit_ledger creada';
END
GO

-- FONTIME
IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name = 'audit_ledger' AND schema_id = SCHEMA_ID('dome_fontime'))
BEGIN
    CREATE TABLE dome_fontime.audit_ledger (
        ledger_id           BIGINT IDENTITY(1,1) NOT NULL,
        event_uuid          UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID(),
        actor_uuid          UNIQUEIDENTIFIER NOT NULL,
        actor_ip            NVARCHAR(45) NULL,
        action_type         NVARCHAR(20) NOT NULL,
        target_object       NVARCHAR(128) NULL,
        target_record_id    NVARCHAR(100) NULL,
        action_details      NVARCHAR(MAX) NULL,
        was_successful      BIT NOT NULL DEFAULT 1,
        confidentiality_lvl TINYINT DEFAULT 2,
        recorded_at         DATETIME2(7) NOT NULL DEFAULT SYSUTCDATETIME(),
        row_hash AS HASHBYTES('SHA2_256', CONCAT(CAST(ledger_id AS NVARCHAR), '|', action_type, '|', CONVERT(NVARCHAR(30), recorded_at, 126))) PERSISTED,
        CONSTRAINT PK_fontime_ledger PRIMARY KEY (ledger_id)
    );
    PRINT '✅ Tabla dome_fontime.audit_ledger creada';
END
GO

-- ═══════════════════════════════════════════════════════════════════════════════
-- SECCIÓN 4: ÍNDICES DE RENDIMIENTO
-- ═══════════════════════════════════════════════════════════════════════════════

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_paver_identity_dept')
    CREATE NONCLUSTERED INDEX IX_paver_identity_dept ON dome_paver.identity_anchors (department_id) INCLUDE (role_id, is_active);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_relem_identity_dept')
    CREATE NONCLUSTERED INDEX IX_relem_identity_dept ON dome_relem.identity_anchors (department_id) INCLUDE (role_id, is_active);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_fontime_identity_dept')
    CREATE NONCLUSTERED INDEX IX_fontime_identity_dept ON dome_fontime.identity_anchors (department_id) INCLUDE (role_id, is_active);

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_paver_ledger_time')
    CREATE NONCLUSTERED INDEX IX_paver_ledger_time ON dome_paver.audit_ledger (recorded_at DESC);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_relem_ledger_time')
    CREATE NONCLUSTERED INDEX IX_relem_ledger_time ON dome_relem.audit_ledger (recorded_at DESC);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_fontime_ledger_time')
    CREATE NONCLUSTERED INDEX IX_fontime_ledger_time ON dome_fontime.audit_ledger (recorded_at DESC);

GO

PRINT '✅ Índices de rendimiento creados para las 3 empresas';
PRINT '';
PRINT '═══════════════════════════════════════════════════════════════════════════════';
PRINT '  CÚPULAS DE EMPRESA CREADAS EXITOSAMENTE';
PRINT '  Esquemas: dome_paver, dome_relem, dome_fontime';
PRINT '  Siguiente: Ejecutar script de políticas RLS para aislamiento departamental';
PRINT '═══════════════════════════════════════════════════════════════════════════════';
GO
