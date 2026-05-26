-- =========================================================================
-- V244: RLS AUDIT TRIGGERS & LOGGING (Executable via SSMS)
-- Fecha: 2026-04-22
-- Propósito: Implementar audit logging para RLS events
-- =========================================================================

USE [PaverBD];
GO

PRINT '=== V244: RLS AUDIT TRIGGERS & LOGGING ===';
PRINT '';

-- =======================================================================
-- PARTE 1: VALIDACIÓN PRE-EJECUCIÓN
-- =======================================================================
PRINT '=== VALIDACIÓN PRE-EJECUCIÓN ===';

IF NOT EXISTS (SELECT * FROM sys.objects WHERE name = 'rls_audit_log' AND schema_id = SCHEMA_ID('compliance'))
BEGIN
    PRINT '❌ ERROR: Tabla compliance.rls_audit_log no existe';
    RAISERROR ('Tabla rls_audit_log requerida', 16, 1);
END;

PRINT '✅ Pre-validación completada';
PRINT '';

-- =======================================================================
-- PARTE 2: CREAR STORED PROCEDURE PARA LOGGING RLS EVENTS
-- =======================================================================
PRINT '=== CREANDO STORED PROCEDURE PARA RLS LOGGING ===';

CREATE OR ALTER PROCEDURE compliance.sp_log_rls_event
    @event_type NVARCHAR(100),
    @table_name NVARCHAR(256),
    @user_id NVARCHAR(256),
    @company_id INT,
    @record_count INT = NULL,
    @blocked_count INT = NULL,
    @allowed_count INT = NULL,
    @reason NVARCHAR(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    BEGIN TRY
        INSERT INTO compliance.rls_audit_log
            (event_type, table_name, user_id, company_id, record_count, blocked_count, allowed_count, reason, event_date)
        VALUES
            (@event_type, @table_name, @user_id, @company_id, @record_count, @blocked_count, @allowed_count, @reason, SYSDATETIME());

        RETURN 0;
    END TRY
    BEGIN CATCH
        PRINT '❌ ERROR en sp_log_rls_event: ' + ERROR_MESSAGE();
        RETURN -1;
    END CATCH;
END;

PRINT '✅ Stored procedure sp_log_rls_event creada';
PRINT '';

-- =======================================================================
-- PARTE 3: CREAR TRIGGERS PARA LOGGING
-- =======================================================================
PRINT '=== CREANDO AUDIT TRIGGERS ===';

-- TRIGGER 1: RLS access logging en box00_adn.staff (HR data)
BEGIN
    IF OBJECT_ID('compliance.trg_rls_audit_staff_access', 'TR') IS NOT NULL
        DROP TRIGGER compliance.trg_rls_audit_staff_access;

    CREATE TRIGGER compliance.trg_rls_audit_staff_access
    ON box00_adn.staff
    AFTER SELECT
    AS
    BEGIN
        SET NOCOUNT ON;

        -- Log cuando user lee staff data
        DECLARE @user_id NVARCHAR(256) = CAST(SESSION_CONTEXT(N'user_id') AS NVARCHAR(256));
        DECLARE @company_id INT = CAST(SESSION_CONTEXT(N'company_id') AS INT);

        IF @user_id IS NOT NULL
        BEGIN
            EXEC compliance.sp_log_rls_event
                @event_type = 'SELECT_STAFF',
                @table_name = 'box00_adn.staff',
                @user_id = @user_id,
                @company_id = @company_id,
                @reason = 'HR staff data accessed via RLS filter';
        END;
    END;

    PRINT '✅ Trigger creado: trg_rls_audit_staff_access';
END;
GO

-- TRIGGER 2: RLS access logging en rrhh.salaries (CRÍTICO - salary data)
BEGIN
    IF OBJECT_ID('compliance.trg_rls_audit_salaries_access', 'TR') IS NOT NULL
        DROP TRIGGER compliance.trg_rls_audit_salaries_access;

    CREATE TRIGGER compliance.trg_rls_audit_salaries_access
    ON rrhh.salaries
    AFTER SELECT
    AS
    BEGIN
        SET NOCOUNT ON;

        -- Log cuando user lee salary data (PII)
        DECLARE @user_id NVARCHAR(256) = CAST(SESSION_CONTEXT(N'user_id') AS NVARCHAR(256));
        DECLARE @company_id INT = CAST(SESSION_CONTEXT(N'company_id') AS INT);

        IF @user_id IS NOT NULL
        BEGIN
            EXEC compliance.sp_log_rls_event
                @event_type = 'SELECT_SALARY',
                @table_name = 'rrhh.salaries',
                @user_id = @user_id,
                @company_id = @company_id,
                @reason = 'Salary data accessed - CRÍTICO: PII';
        END;
    END;

    PRINT '✅ Trigger creado: trg_rls_audit_salaries_access';
END;
GO

-- TRIGGER 3: RLS access logging en rrhh.biometric_templates (CRÍTICO - biometric data)
BEGIN
    IF OBJECT_ID('compliance.trg_rls_audit_biometric_access', 'TR') IS NOT NULL
        DROP TRIGGER compliance.trg_rls_audit_biometric_access;

    CREATE TRIGGER compliance.trg_rls_audit_biometric_access
    ON rrhh.biometric_templates
    AFTER SELECT
    AS
    BEGIN
        SET NOCOUNT ON;

        -- Log cuando user lee biometric data (GDPR)
        DECLARE @user_id NVARCHAR(256) = CAST(SESSION_CONTEXT(N'user_id') AS NVARCHAR(256));
        DECLARE @company_id INT = CAST(SESSION_CONTEXT(N'company_id') AS INT);

        IF @user_id IS NOT NULL
        BEGIN
            EXEC compliance.sp_log_rls_event
                @event_type = 'SELECT_BIOMETRIC',
                @table_name = 'rrhh.biometric_templates',
                @user_id = @user_id,
                @company_id = @company_id,
                @reason = 'Biometric data accessed - CRÍTICO: GDPR';
        END;
    END;

    PRINT '✅ Trigger creado: trg_rls_audit_biometric_access';
END;
GO

-- TRIGGER 4: RLS access logging en commercial.concilio_v27 (Financial data)
BEGIN
    IF OBJECT_ID('compliance.trg_rls_audit_concilio_access', 'TR') IS NOT NULL
        DROP TRIGGER compliance.trg_rls_audit_concilio_access;

    CREATE TRIGGER compliance.trg_rls_audit_concilio_access
    ON commercial.concilio_v27
    AFTER SELECT
    AS
    BEGIN
        SET NOCOUNT ON;

        -- Log cuando user lee financial data
        DECLARE @user_id NVARCHAR(256) = CAST(SESSION_CONTEXT(N'user_id') AS NVARCHAR(256));
        DECLARE @company_id INT = CAST(SESSION_CONTEXT(N'company_id') AS INT);

        IF @user_id IS NOT NULL
        BEGIN
            EXEC compliance.sp_log_rls_event
                @event_type = 'SELECT_FINANCIAL',
                @table_name = 'commercial.concilio_v27',
                @user_id = @user_id,
                @company_id = @company_id,
                @reason = 'Financial data accessed via RLS filter';
        END;
    END;

    PRINT '✅ Trigger creado: trg_rls_audit_concilio_access';
END;
GO

-- TRIGGER 5: RLS access logging en engineering.dies (Engineering data)
BEGIN
    IF OBJECT_ID('compliance.trg_rls_audit_dies_access', 'TR') IS NOT NULL
        DROP TRIGGER compliance.trg_rls_audit_dies_access;

    CREATE TRIGGER compliance.trg_rls_audit_dies_access
    ON engineering.dies
    AFTER SELECT
    AS
    BEGIN
        SET NOCOUNT ON;

        -- Log cuando user lee die master data
        DECLARE @user_id NVARCHAR(256) = CAST(SESSION_CONTEXT(N'user_id') AS NVARCHAR(256));
        DECLARE @company_id INT = CAST(SESSION_CONTEXT(N'company_id') AS INT);

        IF @user_id IS NOT NULL
        BEGIN
            EXEC compliance.sp_log_rls_event
                @event_type = 'SELECT_ENGINEERING',
                @table_name = 'engineering.dies',
                @user_id = @user_id,
                @company_id = @company_id,
                @reason = 'Die master data accessed via RLS filter';
        END;
    END;

    PRINT '✅ Trigger creado: trg_rls_audit_dies_access';
END;
GO

-- =======================================================================
-- PARTE 4: CREAR ÍNDICES EN AUDIT LOG PARA PERFORMANCE
-- =======================================================================
PRINT '';
PRINT '=== CREANDO ÍNDICES PARA AUDIT LOG ===';

IF NOT EXISTS (SELECT * FROM sys.indexes WHERE name = 'idx_rls_audit_log_user_date')
BEGIN
    CREATE NONCLUSTERED INDEX idx_rls_audit_log_user_date
    ON compliance.rls_audit_log (user_id, event_date)
    INCLUDE (event_type, table_name, company_id);
    PRINT '✅ Índice creado: idx_rls_audit_log_user_date';
END;

IF NOT EXISTS (SELECT * FROM sys.indexes WHERE name = 'idx_rls_audit_log_event_date')
BEGIN
    CREATE NONCLUSTERED INDEX idx_rls_audit_log_event_date
    ON compliance.rls_audit_log (event_date DESC)
    INCLUDE (event_type, user_id, company_id);
    PRINT '✅ Índice creado: idx_rls_audit_log_event_date';
END;

-- =======================================================================
-- PARTE 5: CREAR VISTAS PARA REPORTING
-- =======================================================================
PRINT '';
PRINT '=== CREANDO VISTAS PARA REPORTING ===';

CREATE OR ALTER VIEW compliance.v_rls_audit_summary AS
SELECT
    event_date as fecha,
    event_type as tipo_evento,
    table_name as tabla,
    user_id as usuario,
    company_id as empresa,
    COUNT(*) as eventos,
    SUM(ISNULL(record_count, 0)) as registros_leidos,
    SUM(ISNULL(blocked_count, 0)) as registros_bloqueados
FROM compliance.rls_audit_log
GROUP BY event_date, event_type, table_name, user_id, company_id;

PRINT '✅ Vista creada: v_rls_audit_summary';

CREATE OR ALTER VIEW compliance.v_rls_data_access AS
SELECT
    log_id,
    event_date as acceso_fecha,
    event_type as tipo,
    table_name as tabla,
    user_id as usuario,
    company_id as empresa,
    record_count as registros,
    reason as razon
FROM compliance.rls_audit_log
ORDER BY event_date DESC;

PRINT '✅ Vista creada: v_rls_data_access';

-- =======================================================================
-- PARTE 6: VALIDACIÓN FINAL
-- =======================================================================
PRINT '';
PRINT '=== VALIDACIÓN FINAL ===';

-- Contar triggers creados
DECLARE @trigger_count INT;
SELECT @trigger_count = COUNT(*) FROM sys.objects
WHERE type = 'TR' AND name LIKE 'trg_rls_audit%';

PRINT '✅ Total triggers creados: ' + CAST(@trigger_count AS VARCHAR) + '/5';

-- Listar todos los triggers
PRINT '';
PRINT 'Triggers implementados:';
SELECT
    OBJECT_NAME(object_id) as trigger_name,
    parent_object_id,
    OBJECT_NAME(parent_object_id) as tabla_padre,
    create_date
FROM sys.objects
WHERE type = 'TR' AND name LIKE 'trg_rls_audit%'
ORDER BY name;

PRINT '';
PRINT '✅ V244: RLS AUDIT TRIGGERS & LOGGING COMPLETADO';
PRINT '';
PRINT 'Próximo paso: V245 - RLS data masking functions';

-- =======================================================================
-- FIN V244
-- =======================================================================
GO
