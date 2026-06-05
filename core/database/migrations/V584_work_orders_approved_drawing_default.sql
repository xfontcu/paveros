-- V584 — work_orders.approved_drawing DEFAULT 0
-- Bug detectado smoke E2E S12: create_work_order falla con NULL en approved_drawing.
-- Columna BIT NOT NULL sin DEFAULT. Endpoint backend no lo provee.
-- Trigger trg_block_work_order_without_approved_drawing solo valida si
-- status IN ('manufacturing','in_progress') → DEFAULT 0 es seguro para 'draft'.
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET NOCOUNT ON;
GO

DECLARE @df SYSNAME;
SELECT @df = dc.name FROM sys.default_constraints dc
JOIN sys.columns c ON c.object_id=dc.parent_object_id AND c.column_id=dc.parent_column_id
WHERE c.object_id=OBJECT_ID('maintenance.work_orders') AND c.name='approved_drawing';

IF @df IS NULL
BEGIN
    ALTER TABLE maintenance.work_orders
        ADD CONSTRAINT DF_work_orders_approved_drawing DEFAULT 0 FOR approved_drawing;
    PRINT 'V584 — DF_work_orders_approved_drawing creado (DEFAULT 0).';
END
ELSE PRINT 'V584 — DEFAULT ya existe: ' + @df;
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='584')
INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
VALUES ('584', 'V584_work_orders_approved_drawing_default.sql', '__V584_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO
