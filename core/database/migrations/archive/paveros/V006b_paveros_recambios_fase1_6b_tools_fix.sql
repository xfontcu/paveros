/*
================================================================================
  PaverOS V006b — Fix tools tables (V006 falló en BLOQUE 9c)
================================================================================
  Autor: Opus (corrección manual tras fallo V006 sp_executesql)
  Fecha: 2026-05-17
  Crea las 3 tablas tools_* que V006 no completó.
================================================================================
*/

SET XACT_ABORT ON;
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

PRINT '=== V006b: creando tablas tools_* faltantes ===';
GO

-- Tabla tools_inventory (Decisión 6: 3 estados, Decisión 7: stock + barcode preparado)
IF NOT EXISTS (SELECT 1 FROM sys.tables t JOIN sys.schemas s ON t.schema_id=s.schema_id WHERE s.name='master' AND t.name='tools_inventory')
BEGIN
    CREATE TABLE master.tools_inventory (
        tool_id UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_tools_inventory_pk DEFAULT NEWSEQUENTIALID() CONSTRAINT PK_tools_inventory PRIMARY KEY CLUSTERED,
        tool_code NVARCHAR(50) NOT NULL CONSTRAINT UQ_tools_inventory_code UNIQUE,
        description NVARCHAR(200) NOT NULL,
        tool_type NVARCHAR(50) NOT NULL,
        category_id UNIQUEIDENTIFIER NULL,
        current_stock_qty INT NOT NULL CONSTRAINT DF_tools_inventory_stock DEFAULT 0 CONSTRAINT CK_tools_inventory_stock CHECK (current_stock_qty >= 0),
        avg_grinding_count INT NOT NULL CONSTRAINT DF_tools_inventory_grindings DEFAULT 0,
        tracking_mode NVARCHAR(20) NOT NULL CONSTRAINT DF_tools_inventory_mode DEFAULT 'aggregate' CONSTRAINT CK_tools_inventory_mode CHECK (tracking_mode IN ('aggregate','individual')),
        lifecycle_status NVARCHAR(20) NOT NULL CONSTRAINT DF_tools_inventory_status DEFAULT 'comprado' CONSTRAINT CK_tools_inventory_status CHECK (lifecycle_status IN ('comprado','afilado','desechado')),
        company_id UNIQUEIDENTIFIER NOT NULL,
        created_at DATETIME2 NOT NULL CONSTRAINT DF_tools_inventory_created DEFAULT SYSUTCDATETIME(),
        updated_at DATETIME2 NULL
    );
    PRINT '[V006b] master.tools_inventory creada.';
END
ELSE PRINT '[V006b] master.tools_inventory ya existe.';
GO

-- Tabla tool_instances (vacía por defecto, preparada para Decisión 7)
IF NOT EXISTS (SELECT 1 FROM sys.tables t JOIN sys.schemas s ON t.schema_id=s.schema_id WHERE s.name='master' AND t.name='tool_instances')
BEGIN
    CREATE TABLE master.tool_instances (
        instance_id UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_tool_instances_pk DEFAULT NEWSEQUENTIALID() CONSTRAINT PK_tool_instances PRIMARY KEY CLUSTERED,
        tool_id UNIQUEIDENTIFIER NOT NULL CONSTRAINT FK_tool_instances_tool REFERENCES master.tools_inventory(tool_id),
        barcode_id NVARCHAR(50) NOT NULL CONSTRAINT UQ_tool_instances_barcode UNIQUE,
        purchased_at DATETIME2 NOT NULL CONSTRAINT DF_tool_instances_purchased DEFAULT SYSUTCDATETIME(),
        grinding_count INT NOT NULL CONSTRAINT DF_tool_instances_grindings DEFAULT 0,
        expected_max_grindings INT NULL,
        lifecycle_status NVARCHAR(20) NOT NULL CONSTRAINT DF_tool_instances_status DEFAULT 'comprado' CONSTRAINT CK_tool_instances_status CHECK (lifecycle_status IN ('comprado','afilado','desechado')),
        discarded_at DATETIME2 NULL,
        discarded_reason NVARCHAR(500) NULL
    );
    PRINT '[V006b] master.tool_instances creada.';
END
ELSE PRINT '[V006b] master.tool_instances ya existe.';
GO

-- Tabla tool_movements
IF NOT EXISTS (SELECT 1 FROM sys.tables t JOIN sys.schemas s ON t.schema_id=s.schema_id WHERE s.name='master' AND t.name='tool_movements')
BEGIN
    CREATE TABLE master.tool_movements (
        movement_id UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_tool_movements_pk DEFAULT NEWSEQUENTIALID() CONSTRAINT PK_tool_movements PRIMARY KEY CLUSTERED,
        tool_id UNIQUEIDENTIFIER NOT NULL CONSTRAINT FK_tool_movements_tool REFERENCES master.tools_inventory(tool_id),
        instance_id UNIQUEIDENTIFIER NULL CONSTRAINT FK_tool_movements_instance REFERENCES master.tool_instances(instance_id),
        movement_type NVARCHAR(20) NOT NULL CONSTRAINT CK_tool_movements_type CHECK (movement_type IN ('in','out','grinding','discard','adjust')),
        quantity INT NOT NULL CONSTRAINT DF_tool_movements_qty DEFAULT 1,
        occurred_at DATETIME2 NOT NULL CONSTRAINT DF_tool_movements_occurred DEFAULT SYSUTCDATETIME(),
        occurred_by UNIQUEIDENTIFIER NULL,
        notes NVARCHAR(500) NULL
    );
    PRINT '[V006b] master.tool_movements creada.';
END
ELSE PRINT '[V006b] master.tool_movements ya existe.';
GO

-- Índices
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID('master.tools_inventory') AND name='IX_tools_inventory_type')
    CREATE INDEX IX_tools_inventory_type ON master.tools_inventory(tool_type, lifecycle_status);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID('master.tool_movements') AND name='IX_tool_movements_tool')
    CREATE INDEX IX_tool_movements_tool ON master.tool_movements(tool_id, occurred_at DESC);
GO

PRINT '=== V006b completado: 3 tablas tools_* + 2 índices creados ===';
GO

-- Verificación
SELECT s.name + '.' + t.name AS tabla FROM sys.tables t JOIN sys.schemas s ON t.schema_id=s.schema_id WHERE s.name='master' AND t.name LIKE 'tool%' ORDER BY tabla;
GO
