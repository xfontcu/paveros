SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

-- Disable DDL protection
IF EXISTS (SELECT 1 FROM sys.triggers WHERE name = 'trg_protect_critical_tables' AND parent_class_desc = 'DATABASE')
    DISABLE TRIGGER trg_protect_critical_tables ON DATABASE;
GO

-- Fix trigger 1: current_length_mm <= nominal_length_mm
IF OBJECT_ID('engineering.trg_ci_length_check', 'TR') IS NOT NULL
    DROP TRIGGER engineering.trg_ci_length_check;
GO

CREATE TRIGGER engineering.trg_ci_length_check
ON engineering.component_instances
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(current_length_mm) RETURN;

    IF EXISTS (
        SELECT 1
        FROM inserted i
        JOIN engineering.die_components dc ON dc.id = i.component_def_id
        WHERE i.current_length_mm IS NOT NULL
          AND dc.nominal_length_mm IS NOT NULL
          AND i.current_length_mm > dc.nominal_length_mm
    )
    BEGIN
        RAISERROR('current_length_mm cannot exceed nominal_length_mm of the component definition', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END
END;
GO

PRINT '  [OK] trg_ci_length_check trigger recreated with correct columns';
GO

-- Fix trigger 2: regrind_count <= max_regrind_cycles
IF OBJECT_ID('engineering.trg_ci_regrind_check', 'TR') IS NOT NULL
    DROP TRIGGER engineering.trg_ci_regrind_check;
GO

CREATE TRIGGER engineering.trg_ci_regrind_check
ON engineering.component_instances
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(regrind_count) RETURN;

    IF EXISTS (
        SELECT 1
        FROM inserted i
        JOIN engineering.die_components dc ON dc.id = i.component_def_id
        WHERE i.regrind_count IS NOT NULL
          AND dc.max_regrind_cycles IS NOT NULL
          AND dc.max_regrind_cycles > 0
          AND i.regrind_count > dc.max_regrind_cycles
    )
    BEGIN
        RAISERROR('regrind_count cannot exceed max_regrind_cycles defined for this component type', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END
END;
GO

PRINT '  [OK] trg_ci_regrind_check trigger recreated with correct columns';
GO

-- Re-enable DDL protection
IF EXISTS (SELECT 1 FROM sys.triggers WHERE name = 'trg_protect_critical_tables' AND parent_class_desc = 'DATABASE')
    ENABLE TRIGGER trg_protect_critical_tables ON DATABASE;
GO

PRINT '=== Migration 137b: Trigger fixes complete ===';
GO
