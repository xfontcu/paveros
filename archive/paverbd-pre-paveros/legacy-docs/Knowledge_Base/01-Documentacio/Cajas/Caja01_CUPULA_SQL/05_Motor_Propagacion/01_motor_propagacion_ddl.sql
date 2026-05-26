-- ═══════════════════════════════════════════════════════════════════════════════
-- MOTOR DE PROPAGACIÓN DDL - Cúpula Cuántica
-- Sincronización automática de cambios de esquema desde dome_master a empresas
-- Versión: 1.0 | Fecha: 2026-02-09
-- ═══════════════════════════════════════════════════════════════════════════════

USE PaverBD;
GO

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

-- ═══════════════════════════════════════════════════════════════════════════════
-- SECCIÓN 1: TABLA DE COLA DE PROPAGACIÓN
-- ═══════════════════════════════════════════════════════════════════════════════

IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name = 'ddl_propagation_queue' AND schema_id = SCHEMA_ID('dome_master'))
BEGIN
    CREATE TABLE dome_master.ddl_propagation_queue (
        queue_id            INT IDENTITY(1,1) PRIMARY KEY,
        ddl_command         NVARCHAR(MAX) NOT NULL,
        command_type        NVARCHAR(50) NOT NULL,  -- 'CREATE', 'ALTER', 'DROP'
        target_schemas      NVARCHAR(200) NOT NULL, -- 'dome_paver,dome_relem,dome_fontime'
        submitted_by        UNIQUEIDENTIFIER NOT NULL,
        submitted_at        DATETIME2(3) DEFAULT SYSDATETIME(),
        is_processed        BIT DEFAULT 0,
        processed_at        DATETIME2(3) NULL,
        error_message       NVARCHAR(MAX) NULL,
        is_dangerous        BIT DEFAULT 0  -- TRUE si es DROP
    );
    PRINT '✅ Tabla ddl_propagation_queue creada';
END
GO

-- ═══════════════════════════════════════════════════════════════════════════════
-- SECCIÓN 2: PROCEDIMIENTO DE PROPAGACIÓN
-- ═══════════════════════════════════════════════════════════════════════════════

IF EXISTS (SELECT 1 FROM sys.procedures WHERE name = 'sp_propagate_ddl' AND schema_id = SCHEMA_ID('dome_master'))
    DROP PROCEDURE dome_master.sp_propagate_ddl;
GO

CREATE PROCEDURE dome_master.sp_propagate_ddl
    @ddl_command NVARCHAR(MAX),
    @command_type NVARCHAR(50),
    @submitted_by UNIQUEIDENTIFIER
AS
BEGIN
    SET NOCOUNT ON;
    
    DECLARE @is_dangerous BIT = 0;
    DECLARE @queue_id INT;
    
    -- Detectar comandos peligrosos
    IF @command_type = 'DROP' OR @ddl_command LIKE '%DROP%'
        SET @is_dangerous = 1;
    
    -- Insertar en cola
    INSERT INTO dome_master.ddl_propagation_queue 
    (ddl_command, command_type, target_schemas, submitted_by, is_dangerous)
    VALUES 
    (@ddl_command, @command_type, 'dome_paver,dome_relem,dome_fontime', @submitted_by, @is_dangerous);
    
    SET @queue_id = SCOPE_IDENTITY();
    
    -- Si no es peligroso, ejecutar inmediatamente
    IF @is_dangerous = 0
    BEGIN
        EXEC dome_master.sp_execute_ddl_queue @queue_id;
    END
    ELSE
    BEGIN
        PRINT '⚠️ Comando DDL peligroso detectado. Requiere aprobación manual.';
    END;
END;
GO

PRINT '✅ Procedimiento sp_propagate_ddl creado';
GO

-- ═══════════════════════════════════════════════════════════════════════════════
-- SECCIÓN 3: EJECUTOR DE COLA DDL
-- ═══════════════════════════════════════════════════════════════════════════════

IF EXISTS (SELECT 1 FROM sys.procedures WHERE name = 'sp_execute_ddl_queue' AND schema_id = SCHEMA_ID('dome_master'))
    DROP PROCEDURE dome_master.sp_execute_ddl_queue;
GO

CREATE PROCEDURE dome_master.sp_execute_ddl_queue
    @queue_id INT
AS
BEGIN
    SET NOCOUNT ON;
    
    DECLARE @ddl_command NVARCHAR(MAX);
    DECLARE @target_schemas NVARCHAR(200);
    DECLARE @error_msg NVARCHAR(MAX);
    DECLARE @schema_name NVARCHAR(50);
    DECLARE @modified_ddl NVARCHAR(MAX);
    
    -- Obtener comando
    SELECT 
        @ddl_command = ddl_command,
        @target_schemas = target_schemas
    FROM dome_master.ddl_propagation_queue
    WHERE queue_id = @queue_id AND is_processed = 0;
    
    IF @ddl_command IS NULL
    BEGIN
        PRINT '⚠️ Queue ID no encontrado o ya procesado';
        RETURN;
    END;
    
    -- Propagar a cada esquema
    BEGIN TRY
        -- Pàver
        SET @modified_ddl = REPLACE(@ddl_command, 'dome_master', 'dome_paver');
        EXEC sp_executesql @modified_ddl;
        
        -- Relem
        SET @modified_ddl = REPLACE(@ddl_command, 'dome_master', 'dome_relem');
        EXEC sp_executesql @modified_ddl;
        
        -- Fontime
        SET @modified_ddl = REPLACE(@ddl_command, 'dome_master', 'dome_fontime');
        EXEC sp_executesql @modified_ddl;
        
        -- Marcar como procesado
        UPDATE dome_master.ddl_propagation_queue
        SET is_processed = 1, processed_at = SYSDATETIME()
        WHERE queue_id = @queue_id;
        
        PRINT '✅ DDL propagado exitosamente a las 3 empresas';
    END TRY
    BEGIN CATCH
        SET @error_msg = ERROR_MESSAGE();
        
        UPDATE dome_master.ddl_propagation_queue
        SET error_message = @error_msg
        WHERE queue_id = @queue_id;
        
        PRINT '❌ Error en propagación: ' + @error_msg;
    END CATCH;
END;
GO

PRINT '✅ Procedimiento sp_execute_ddl_queue creado';
GO

PRINT '';
PRINT '═══════════════════════════════════════════════════════════════════════════════';
PRINT '  MOTOR DE PROPAGACIÓN DDL IMPLEMENTADO';
PRINT '  - Sincronización automática dome_master → empresas';
PRINT '  - Protección contra comandos DROP';
PRINT '  - Cola de ejecución auditada';
PRINT '═══════════════════════════════════════════════════════════════════════════════';
GO
